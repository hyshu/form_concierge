import { readdirSync, readFileSync } from 'node:fs';
import { DatabaseSync, type SQLInputValue } from 'node:sqlite';
import { URL } from 'node:url';

import type { Env } from '../src/types';
import { d1Database, d1Result, emptyD1Raw, stubRateLimiter, stubSecretsStoreEnv } from './helpers';

/** Runs the real migrations and exposes the SQLite database to the Worker handlers. */
export function surveyDatabase(beforeMigration?: (db: DatabaseSync, file: string) => void) {
  const db = new DatabaseSync(':memory:');
  const migrations = new URL('../migrations/', import.meta.url);
  for (const file of readdirSync(migrations)
    .filter((name) => name.endsWith('.sql'))
    .sort()) {
    beforeMigration?.(db, file);
    db.exec(readFileSync(new URL(file, migrations), 'utf8'));
  }
  const database = d1Database((sql) => {
    const statement = db.prepare(sql);
    let values: SQLInputValue[] = [];
    return {
      bind(...bound: unknown[]) {
        values = bound as SQLInputValue[];
        return this;
      },
      async first<T>() {
        return (statement.get(...values) ?? null) as T | null;
      },
      async all<T>() {
        return d1Result(statement.all(...values) as T[]);
      },
      async run<T>() {
        statement.run(...values);
        return d1Result<T>([]);
      },
      raw: emptyD1Raw,
    } satisfies D1PreparedStatement;
  });
  database.batch = async <T>(statements: D1PreparedStatement[]) => {
    db.exec('BEGIN');
    try {
      const results: D1Result<T>[] = [];
      for (const statement of statements) results.push(await statement.all<T>());
      db.exec('COMMIT');
      return results;
    } catch (error) {
      db.exec('ROLLBACK');
      throw error;
    }
  };
  const env: Env = {
    DB: database,
    MEDIA_BUCKET: {} as R2Bucket,
    PUBLIC_BASE_URL: 'https://api.example.com',
    PUBLIC_FORM_ASSET_BASE_URL: 'https://forms.example.com',
    LOGIN_RATE_LIMITER: stubRateLimiter(),
    ANON_CREATE_RATE_LIMITER: stubRateLimiter(),
    ...stubSecretsStoreEnv(),
  };
  return { db, env };
}
