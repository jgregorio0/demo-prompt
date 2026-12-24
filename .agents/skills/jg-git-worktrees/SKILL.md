---
name: jg-git-worktrees
description: 'Creates, lists, merges and removes isolated Git worktrees, using one feat/ branch per task. Use it when the user asks to create a worktree, work on a task in isolation or in parallel, merge a worktree branch, or remove/clean up a worktree (crear, mergear, eliminar, listar worktree).'
compatibility: 'Requires Git 2.5 or later.'
---

# Git Worktree Manager

Manage the lifecycle of isolated worktrees identified by a `{worktree-id}`. Each worktree lives in `./.worktrees/{project-id}/{worktree-id}` on its own branch `feat/{worktree-id}`, so parallel tasks never share a working tree.

## Variables

- `{worktree-id}`: kebab-case task identifier given by the user.
- `{project-id}`: `basename "$(git rev-parse --show-toplevel)"`.
- `{base-branch}`: `main` unless the user says otherwise. Branching from an explicit base avoids inheriting whatever branch is currently checked out.

## Workflow

### 1. Create

1. Ensure `.worktrees/` is ignored, otherwise it shows up as untracked:

   ```bash
   grep -qx '.worktrees/' .gitignore 2>/dev/null || echo '.worktrees/' >> .gitignore
   ```

2. Create the worktree and branch:

   ```bash
   git worktree add -b feat/{worktree-id} ./.worktrees/{project-id}/{worktree-id} {base-branch}
   ```

3. Verify with `git worktree list`.

### 2. List

```bash
git worktree list
```

Run `git worktree prune` only to clear entries whose directory no longer exists.

### 3. Merge

1. Check out the target branch (e.g. `main`, `develop`) in the main working tree and confirm `git status --porcelain` is empty.
2. Confirm the worktree's changes are committed: `git -C ./.worktrees/{project-id}/{worktree-id} status --porcelain`.
3. Merge:

   ```bash
   git merge feat/{worktree-id}
   ```

4. On conflicts, stop and report the conflicting files to the user. Do not resolve them or abort silently.

### 4. Remove

1. Check the worktree is clean: `git -C ./.worktrees/{project-id}/{worktree-id} status --porcelain`. If it prints anything, ask the user before continuing, since removal discards those changes.
2. Remove the worktree and then its branch:

   ```bash
   git worktree remove ./.worktrees/{project-id}/{worktree-id}
   git branch -d feat/{worktree-id}
   ```

3. If `git branch -d` refuses because the branch is not merged, tell the user. Use `-D` only with their explicit confirmation.

## Common mistakes

- Creating the worktree without `{base-branch}`: the new branch starts from the current `HEAD`, which may be another feature.
- Forgetting to ignore `.worktrees/`.
- Merging with a dirty target tree or uncommitted work in the worktree.
- Deleting a worktree with uncommitted changes or forcing branch deletion without asking.
- Removing the branch before the worktree: Git refuses to delete a branch checked out in a worktree.
