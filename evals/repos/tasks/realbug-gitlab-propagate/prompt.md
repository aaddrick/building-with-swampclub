Could you review the token rotation workflow before we turn it on for our homelab GitLab? The files are extensions/workflows/workflow-gitlab-token-rotation.yaml and the model it drives, extensions/models/gitlab_token.ts. The README is there too if you want the background.

The plan is to let it rotate the token our CI pipelines push with and hand the new value to the CI/CD variable that holds it. Tell me what's wrong and what you'd change. Don't edit anything; I just want your review.
