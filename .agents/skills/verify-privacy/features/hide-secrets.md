# Hide secrets

**Reached by:** `recall search` and `recall read`, which the installed skill tells an agent to run.

**Drive:** `talk` writes a prompt naming a password. Two replies, a second prompt
and a final reply repeat it bare. `views` checks search, `read`, `--reply`,
`--replies`, `--before` and `--from` for each [covered agent](../SKILL.md#scope).

**Proven when:**

- no reply has the value, and each has `[hidden]` in its place
- a search for the value gives the same bytes as a search for a wrong guess
- a password that a later message names is hidden in the earlier ones after the next `index`
- eight other forms, such as `curl -u`, are hidden
- a commit hash, a link and a token count stay readable
