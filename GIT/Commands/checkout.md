
# 1. Switch between branches

git checkout <branch-name>
    Switching between existing branches.

git checkout - 
    Switch to previous branch.

--------------------------------------------------------------------------------------------------------------------------------
# 2. Creating and Switching to New Branch

git checkout -b <new-branch-name>
    Create and switch to new branch

git checkout -b <new-branch-name> <hash>
    Creating Branch from Specific Commit

--------------------------------------------------------------------------------------------------------------------------------
# 3. Restoring Files (Discarding Changes)

git checkout -- file1.ts file2.ts file3.ts
(or)
git restore file1.ts
    Restore file to last committed version

git checkout -- .
(or)
git restore .
    Discard all changes in working directory

git checkout <hash> -- file1.ts
    Restore File from Specific Commit

--------------------------------------------------------------------------------------------------------------------------------
# Checking Out Remote Branch
// Your teammate created a branch on GitHub
// You want to work on it locally

git fetch origin
    Fetch all remote branches

git branch -a
    See all branches (including remote)
// * main
//   remotes/origin/main
//   remotes/origin/feature/payment-gateway

git checkout feature/payment-gateway
    Checkout remote branch (creates local tracking branch)

// Git automatically creates local branch tracking origin/feature/payment-gateway
// Same as:
// git checkout -b feature/payment-gateway origin/feature/payment-gateway

--------------------------------------------------------------------------------------------------------------------------------
# Detached HEAD State
// Checkout a specific commit (not a branch)
// Normal state: HEAD -> main -> abc1234
// Detached HEAD: HEAD -> def5678 (not on any branch!)

git log --oneline
// abc1234 Latest
// def5678 Add MongoDB
// ghi9012 Initial

git checkout def5678
    Checkout old commit to inspect it

## Getting out of detached head state
git checkout main
    Option 1: Go back to a branch

git checkout -b feature/from-old-commit
    Option 2: Create a branch from this commit

git checkout -
    Option 3: Just look around (don't make changes). Then return to previous branch


