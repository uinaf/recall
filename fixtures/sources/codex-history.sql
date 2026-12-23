CREATE TABLE thread_items(
  thread_id TEXT NOT NULL, turn_id TEXT NOT NULL, item_id TEXT NOT NULL, rollout_ordinal INTEGER NOT NULL,
  created_at_ms INTEGER NOT NULL, item_json TEXT NOT NULL, item_type TEXT NOT NULL DEFAULT '',
  updated_at_ordinal INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (thread_id, turn_id, item_id)
);
INSERT INTO thread_items VALUES
  ('00000000-0000-4000-8000-000000000001', 't1', 'i1', 2, 1767348001000, '{"type":"userMessage","id":"i1","content":[{"type":"text","text":"Keep the index local?"}]}', 'userMessage', 2),
  ('00000000-0000-4000-8000-000000000001', 't1', 'i2', 3, 1767348001000, '{"type":"commandExecution","id":"i2"}', 'commandExecution', 3),
  ('00000000-0000-4000-8000-000000000001', 't1', 'i4', 5, 1767348001000, '{"type":"agentMessage","id":"i4","text":"Yes. Use SQLite."}', 'agentMessage', 5),
  ('00000000-0000-4000-8000-000000000003', 't1', 'i1', 1, 1767348001000, '{"type":"userMessage","id":"i1","content":[{"type":"text","text":"Delegated"}]}', 'userMessage', 1),
  ('00000000-0000-4000-8000-000000000009', 't1', 'i1', 1, 1767348001000, '{"type":"userMessage","id":"i1","content":[{"type":"text","text":"Orphan"}]}', 'userMessage', 1);
