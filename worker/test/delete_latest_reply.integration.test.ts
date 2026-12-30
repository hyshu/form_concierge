import assert from 'node:assert/strict';
import test from 'node:test';
import { URL } from 'node:url';

import { deleteLatestReply, getReplies, listResponses } from '../src/responses';
import { assertHttpErrorAsync } from './helpers';
import { surveyDatabase } from './survey_database';

test('deleting a reply only removes the confirmed latest reply of that response', async (t) => {
  const { db, env } = surveyDatabase();
  t.after(() => db.close());
  db.exec(`
    INSERT INTO projects (id, slug, supported_locales, name) VALUES (1, 'demo', '["en"]', 'Demo');
    INSERT INTO surveys (id, project_id, slug, title_translations, description_translations)
    VALUES (1, 1, 'contact', '{"en":"Contact"}', '{"en":""}');
    INSERT INTO anonymous_accounts (id, token_hash) VALUES ('anon', 'test');
    INSERT INTO survey_responses (id, survey_id, anonymous_account_id) VALUES (1, 1, 'anon'), (2, 1, 'anon');
    INSERT INTO questions (id, survey_id, text_translations, type, order_index, placeholder_translations)
    VALUES (1, 1, '{"en":"Message"}', 'textSingle', 0, '{"en":""}');
    INSERT INTO answers (survey_response_id, question_id, text_value) VALUES (1, 1, 'Original');
    INSERT INTO admin_replies (id, survey_response_id, anonymous_account_id, body, created_at)
    VALUES (10, 1, 'anon', 'First', '2026-07-01T10:00:00.000Z'),
           (11, 1, 'anon', 'Second', '2026-07-01T10:00:00.000Z'),
           (12, 2, 'anon', 'Other response', '2026-07-01T11:00:00.000Z');
  `);
  async function check(ids: number[]) {
    const result = await listResponses(env, 1, new URL('https://example.com'));
    const responses = await result.json<{ id: number; latestReplyId: number | null; replyCount: number }[]>();
    assert.equal(responses.length, 2);
    const response = responses.find((row) => row.id === 1)!;
    assert.equal(response.latestReplyId, ids[0] ?? null);
    assert.equal(response.replyCount, ids.length);
    assert.equal(responses.find((row) => row.id === 2)?.latestReplyId, 12);
    const replies = await (await getReplies(env, 1)).json<{ id: number }[]>();
    assert.deepEqual(
      replies.map((row) => row.id),
      ids,
    );
  }
  const reject = (id: number) =>
    assertHttpErrorAsync(() => deleteLatestReply(env, 1, id), 409, 'The latest reply has changed');

  await check([11, 10]);
  await reject(10);
  await reject(12);
  await check([11, 10]);
  assert.equal((await deleteLatestReply(env, 1, 11)).status, 200);
  await reject(11);
  await check([10]);

  // Another administrator replies while the confirmation dialog is open.
  db.exec(
    "INSERT INTO admin_replies (id, survey_response_id, anonymous_account_id, body, created_at) VALUES (9, 1, 'anon', 'New', '2026-07-02T10:00:00.000Z')",
  );
  await reject(10);
  await check([9, 10]);
  await deleteLatestReply(env, 1, 9);
  await deleteLatestReply(env, 1, 10);
  await reject(10);
  await check([]);
  assert.equal(db.prepare('SELECT text_value FROM answers WHERE survey_response_id = 1').get()?.text_value, 'Original');
});
