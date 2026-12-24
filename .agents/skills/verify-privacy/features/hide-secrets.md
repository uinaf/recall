# Hide secrets

**Reached by:** `recall search` and `recall read`, which the installed skill tells an agent to run.

**Drive:** `talk` writes a prompt that names a password, then two replies, a second prompt and a last reply that repeat it bare. `views` reads all of them through search, `read`, `--reply`, `--replies`, `--before` and `--from`, for each agent, and again from a restored archive.

**Proven when:**

- no reply has the value, and each has `[hidden]` in its place
- a search for the value gives the same bytes as a search for a wrong guess
- a password that a later message names is hidden in the earlier ones after the next `index`
- eight other forms, such as `curl -u`, are hidden
- a commit hash, a link and a token count stay readable
