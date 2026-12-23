CREATE TABLE session_v2(
  id TEXT PRIMARY KEY, project_id TEXT NOT NULL, parent_id TEXT, directory TEXT NOT NULL,
  time_created INTEGER NOT NULL, time_updated INTEGER NOT NULL
);
CREATE TABLE session_message(
  id TEXT PRIMARY KEY, session_id TEXT NOT NULL, type TEXT NOT NULL, seq INTEGER NOT NULL,
  time_created INTEGER NOT NULL, time_updated INTEGER NOT NULL, data TEXT NOT NULL
);
CREATE TABLE session_part(
  message_id TEXT NOT NULL, session_id TEXT NOT NULL, ordinal INTEGER NOT NULL, type TEXT NOT NULL,
  call_id TEXT, time_created INTEGER NOT NULL, time_updated INTEGER NOT NULL, data TEXT NOT NULL,
  PRIMARY KEY (message_id, ordinal)
);
INSERT INTO session_v2 VALUES
  ('ses_root', 'p', NULL, '/demo', 1, 1),
  ('ses_side', 'p', NULL, '/demo', 1, 1);
INSERT INTO session_message VALUES
  ('msg_1', 'ses_root', 'model-switched', 1, 100, 100, '{"model":{"id":"demo"}}'),
  ('msg_2', 'ses_root', 'user', 2, 200, 200, '{"text":"Keep the index local?","metadata":{"agent":"build"}}'),
  ('msg_3', 'ses_root', 'synthetic', 3, 300, 300, '{"text":"Injected reminder"}'),
  ('msg_4', 'ses_root', 'assistant', 4, 400, 400, '{"content":[],"credentialID":"cred_demo","native":{"signature":"sig_demo"}}'),
  ('msg_5', 'ses_root', 'user', 5, 500, 500, '{"text":"Scheduled check","metadata":{"automation":{"id":"a1"}}}'),
  ('msg_6', 'ses_root', 'assistant', 6, 600, 600, '{"content":[{"type":"text","text":"Inline answer \ud83d"}]}'),
  ('msg_7', 'ses_root', 'compaction', 7, 700, 700, '{"summary":"Earlier work"}'),
  ('msg_8', 'ses_root', 'idle', 8, 800, 800, '{"outcome":"done"}'),
  ('msg_9', 'ses_side', 'user', 1, 900, 900, '{"text":"Review the store"}');
INSERT INTO session_part VALUES
  ('msg_4', 'ses_root', 1, 'tool', 'call_1', 400, 400, '{"type":"tool","name":"read","state":{"status":"completed","input":{"path":"README.md"}},"native":{"signature":"sig_demo"}}'),
  ('msg_4', 'ses_root', 2, 'text', NULL, 400, 400, '{"type":"text","text":"Use SQLite."}'),
  ('msg_4', 'ses_root', 0, 'text', NULL, 400, 400, '{"type":"text","text":"Yes."}');
