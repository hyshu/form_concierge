import assert from 'node:assert/strict';
import test from 'node:test';

import { createSurvey, updateSurvey, updateSurveyPublication } from '../src/admin_surveys';
import { getPublicChoices, getPublicProject, getPublicQuestions } from '../src/public_surveys';
import type { SurveyChannel } from '../src/survey_publication';
import { listPublicVisibilityRules } from '../src/visibility_rules';
import { adminPostRequest, adminPutRequest, assertBadRequestAsync } from './helpers';
import { surveyDatabase } from './survey_database';

test('web and app listings independently gate surveys and direct reads after migration', async (t) => {
  const { db, env } = surveyDatabase((db, file) => {
    if (file === '0006_app_listing.sql') {
      db.exec(`
        INSERT INTO projects (id, slug, supported_locales, name) VALUES (1, 'demo', '["en"]', 'Demo');
        INSERT INTO surveys (id, project_id, slug, title_translations, description_translations, status, web_enabled)
        VALUES (1, 1, 'contact', '{"en":"Contact"}', '{"en":""}', 'published', 1),
               (2, 1, 'feedback', '{"en":"Feedback"}', '{"en":""}', 'published', 0);
      `);
    }
  });
  t.after(() => db.close());
  db.exec(`
    INSERT INTO questions (id, survey_id, text_translations, type, order_index, placeholder_translations)
    VALUES (10, 2, '{"en":"Choice"}', 'singleChoice', 0, '{"en":""}'),
           (11, 2, '{"en":"Details"}', 'textSingle', 1, '{"en":""}');
    INSERT INTO choices (question_id, text_translations, order_index) VALUES (10, '{"en":"Yes"}', 0);
    INSERT INTO question_visibility_rules (survey_id, source_question_id, target_question_id, operator)
    VALUES (2, 10, 11, 'isAnswered');
  `);
  async function check(channel: SurveyChannel, ids: number[]) {
    const project = await (await getPublicProject(env, 'demo', channel)).json<{ surveys: { id: number }[] }>();
    assert.deepEqual(project.surveys.map((s) => s.id).sort(), ids);
    const visible = ids.includes(2);
    const questions = await getPublicQuestions(env, 2, channel);
    const choices = await getPublicChoices(env, 10, channel);
    const rules = await listPublicVisibilityRules(env, 2, channel);
    assert.equal((await questions.json<unknown[]>()).length, visible ? 2 : 0);
    assert.equal((await choices.json<unknown[]>()).length, visible ? 1 : 0);
    assert.equal((await rules.json<unknown[]>()).length, visible ? 1 : 0);
  }
  const update = (flags: Record<string, boolean>) =>
    updateSurveyPublication(adminPutRequest('surveys/2/publication', flags), env, 2);

  await check('web', [1]);
  await check('app', []);
  await update({ appListed: true });
  await check('web', [1]);
  await check('app', [2]);
  await update({ webEnabled: true });
  await check('web', [1, 2]);
  await check('app', [2]);
  await update({ appListed: false });
  await check('web', [1, 2]);
  await check('app', []);

  await update({ appListed: true });
  for (const condition of [
    "status = 'draft'",
    "status = 'closed'",
    "starts_at = '2999-01-01'",
    "ends_at = '2000-01-01'",
  ]) {
    db.exec('UPDATE surveys SET ' + condition + ' WHERE id = 2');
    await check('web', [1]);
    await check('app', []);
    db.exec("UPDATE surveys SET status = 'published', starts_at = NULL, ends_at = NULL WHERE id = 2");
  }
});

test('legacy edits preserve publication settings and invalid flags are rejected', async (t) => {
  const { db, env } = surveyDatabase();
  t.after(() => db.close());
  const admin = { id: 'admin', email: 'admin@example.com', scopeNames: ['admin'], created: '2026-01-01T00:00:00.000Z' };
  db.exec(`
    INSERT INTO admins (id, email, password_hash) VALUES ('admin', 'admin@example.com', 'unused');
    INSERT INTO projects (id, slug, supported_locales, name) VALUES (1, 'demo', '["en"]', 'Demo');
  `);
  const survey = {
    projectId: 1,
    slug: 'review',
    titleTranslations: { en: 'Feedback' },
    descriptionTranslations: { en: '' },
  };
  const created = await createSurvey(adminPostRequest('surveys', survey), env, admin);
  const { id, appListed } = await created.json<{ id: number; appListed: boolean }>();
  assert.equal(appListed, false);
  const publication = (flags: Record<string, unknown>) =>
    updateSurveyPublication(adminPutRequest('surveys/1/publication', flags), env, id);
  await publication({ webEnabled: false, appListed: true });
  await assertBadRequestAsync(() => publication({ appListed: 'false' }), 'appListed must be a boolean');
  await assertBadRequestAsync(() => publication({}), 'Expected webEnabled or appListed');
  const edited = await updateSurvey(adminPutRequest('surveys/1', survey), env, id);
  const flags = await edited.json<{ webEnabled: boolean; appListed: boolean }>();
  assert.equal(flags.webEnabled, false);
  assert.equal(flags.appListed, true);
});
