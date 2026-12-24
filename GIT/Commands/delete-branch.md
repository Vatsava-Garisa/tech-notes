
# Delete Merged Branch

git branch -d <branch-name>
    Delete branch. Can't delete branch we're on.

--------------------------------------------------------------------------------------------------------------------------------
# Try to Delete Unmerged Branch

git branch -D <branch-name>
    Force Delete Unmerged Branch

--------------------------------------------------------------------------------------------------------------------------------
# Deleting Remote Branches

git push origin --delete <branch-name>
    Delete remote branch

--------------------------------------------------------------------------------------------------------------------------------
# Delete Both Local and Remote
// Delete local branch first

1 -> git checkout main
2 -> git branch -d <branch-name>
3 -> git push origin --delete <branch-name>


--------------------------------------------------------------------------------------------------------------------------------
# Feature is Complete and Merged

1. Update main branch.
git checkout main
git pull origin main

2. Delete from local.
git branch -d <branch-name>

3. Delete from remote.
git push origin --delete <branch-name>

4. Clean up tracking references.
git fetch --prune

--------------------------------------------------------------------------------------------------------------------------------
# Branch Not Fully Merged

1. Merge it first
git checkout main
git pull origin main
git merge <branch-name>

2. Delete from local.
git branch -d <branch-name>

3. Delete from remote.
git push origin --delete <branch-name>


