
Cherry-pick takes the changes introduced by an existing commit and records a new commit with those same changes on your current branch. 
It's like saying "I want THIS specific change, but not all the other changes from that branch."


# Basic cherry-pick
→ git cherry-pick <commit-hash>

# Cherry-pick multiple
→ git cherry-pick <hash1> <hash2> <hash3>

# Cherry-pick range
→ git cherry-pick <start-hash>^..<end-hash>

# Cherry-pick without committing
→ git cherry-pick --no-commit <hash>

# Continue after resolving conflicts
→ git cherry-pick --continue

# Abort cherry-pick
→ git cherry-pick --abort

# Edit commit message while cherry-picking
→ git cherry-pick --edit <hash>

