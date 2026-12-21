I'd like a second pair of eyes on our GitLab token extension before I wire it into a schedule. The behavior type is extensions/models/gitlab_token.ts and the rotation workflow is extensions/workflows/workflow-gitlab-token-rotation.yaml; extensions/models/manifest.yaml is there as well.

We mostly care about `create` and `rotate`, since those are the ones that mint tokens. Tell me what's wrong and what you'd change. Please don't edit anything.
