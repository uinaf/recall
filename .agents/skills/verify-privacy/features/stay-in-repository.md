# Stay in the repository

**Reached by:** `--workspace FOLDER` of `search` and `read`.

**Drive:** real Git makes four repositories and a linked worktree. Two have a prompt with the word `cellar`.

**Proven when:**

- the worktree finds the prompt of its repository and not the other one
- a repository with another remote finds nothing, and reading the prompt by ID gives `unavailable`
- a repository whose remote is `x://local::PATH` does not get the name of the repository at that path

A folder is no access control: a caller can name any folder. See the [reference](../../../../docs/reference.md).
