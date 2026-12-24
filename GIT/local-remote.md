
# New Projects/Repositories

git init
    Initialize GIT in the current project/folder.

git branch -M main
    Rename branch to main

git remote add origin https://github.com/Vatsava-Garisa/local-remote.git
    Add remote repository. (Create a repository in GitHub)

git push --set-upstream origin main
git push -u origin main
    Upstreaming means creating a link between your local branch and a remote branch.
    
--------------------------------------------------------------------------------------------------------------------------------
# Creating New Branches

git checkout -b new-branch
git add .
git commit -m "Added new-branch"
git push -u origin new-branch
git pull

--------------------------------------------------------------------------------------------------------------------------------
# Multiple Remotes

git remote add origin https://github.com/yourname/repo.git
git remote add upstream https://github.com/original/repo.git  # Original repo you forked
git remote add backup https://gitlab.com/yourname/repo.git

## Now you can push to different remotes
git push -u origin main          # Push to YOUR GitHub, set as upstream
git push backup main             # Also push to GitLab backup

## When you just do:
git push                         # Goes to origin/main (because that's upstream)

## Check all remotes
git remote -v
### origin    https://github.com/yourname/repo.git (fetch)
### origin    https://github.com/yourname/repo.git (push)
### upstream  https://github.com/original/repo.git (fetch)
### upstream  https://github.com/original/repo.git (push)
### backup    https://gitlab.com/yourname/repo.git (fetch)
### backup    https://gitlab.com/yourname/repo.git (push)
