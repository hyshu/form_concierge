// A channel selects a public listing. It does not authenticate the caller.
export type SurveyChannel = 'web' | 'app';

export function publicationColumn(channel: SurveyChannel) {
  return channel === 'app' ? 'app_listed' : 'web_enabled';
}

// Shared by all survey reads, including direct requests for a question's choices.
// The column name always comes from the two constants above.
export function availableSurveySql(channel: SurveyChannel): string {
  return `s.status = 'published' AND s.${publicationColumn(channel)} = 1
    AND (s.starts_at IS NULL OR julianday(s.starts_at) <= julianday('now'))
    AND (s.ends_at IS NULL OR julianday(s.ends_at) >= julianday('now'))`;
}
