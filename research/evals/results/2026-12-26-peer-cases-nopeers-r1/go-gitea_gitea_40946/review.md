Important: 1, Nit: 0, Pre-existing: 0

The route split itself is right. `OrgAssignment` only finds teams the viewer can already see in the list (`services/context/org.go:184-217`), and the POST actions keep `RequireTeamMember`. One problem holds the merge: the repositories tab now shows private repo names to people who can't access those repos.

### Important

**Private repo names exposed: the team repositories page doesn't filter by what the viewer can access**

- `routers/web/web.go:996`: `m.Get("/teams/{team}/repositories", org.TeamRepositories)` is now behind `OrgAssignmentOptions{}`. Before, only team members reached this page. Now any signed-in user reaches it for a public team, and any org member for a limited team.
- `routers/web/org/teams.go:424-426`: the handler calls `repo_model.GetTeamRepositories(ctx, &repo_model.SearchTeamRepoOptions{TeamID: ctx.Org.Team.ID})` with no `Actor`. It then hands every repo to `templates/org/team/repositories.tmpl:35-43`, which prints `{{$.Org.Name}}/{{.Name}}` for each one.
- `models/repo/org_repo.go:37-47` (`toCond`) filters only on `team_repo` and `DoerTokenRepoCond(opts.Actor)`. That helper (`models/repo/repo_list.go:824-828`) returns an empty condition for a normal doer. Nothing checks whether the viewer can access each repo.
- The API already solved this exact case and wrote down why. `routers/api/v1/org/team.go:578-585`: *"A team's repo list is reachable by non-team-members through the team's visibility tier, so never expose repos (incl. their names) the doer cannot access."* It skips any repo where `!permission.HasAnyUnitAccessOrPublicAccess()`. The web handler needs the same per-repo trim before this route can be opened up.
- **Concrete case, using the PR's own test fixtures:** team 2 (`org3/team1`) holds repo 3 (`models/fixtures/team_repo.yml:8-11`). Repo 3 is `org3/repo3` with `is_private: true` (`models/fixtures/repository.yml:65-82`). In the `public` subtest of `TestOrgTeamPageVisibility`, `user5` (not in org3) requests `/org/org3/teams/team1/repositories` and the test expects `200`. That page lists `org3/repo3`. The same happens in the `limited` subtest for `user28` if that user can't access repo3.
- The test only checks status codes, so it misses this. A content check that the outsider does not see `repo3` would catch it.
- The PR body says the page is safe because "the join, leave and edit controls on the page were already limited to team members and owners". That covers the controls but not the data the page lists.

Basis: read. Each step is quoted above. I didn't render the page. The one inferred step is that `user5`/`user28` have no collaborator access to `org3/repo3`. It doesn't change the bug, because the handler lists every team repo regardless of who is viewing.

### Checked and fine
- **Members tab:** pending invites stay owner-only (`templates/org/team/members.tmpl:51`). The member list matches what the API's `GetTeamMembers` already returns to visible-tier viewers (`routers/api/v1/org/team.go:380-397`).
- **Signed-out viewers:** `ctx.Org.Teams` stays empty for them, so the `{team}` lookup returns 404 (`services/context/org.go:184,214-216`).
- **Private orgs and restricted users:** both still get `RequireMember` (`services/context/org.go:98-102`).
- **AI disclosure:** the body carries `Assisted-by:`, which meets CONTRIBUTING.md's "Disclose AI-assisted content clearly".

I wouldn't merge this until `TeamRepositories` filters repos by what the viewer can access, the way `GetTeamRepos` does, and the test checks that a private team repo doesn't appear for the outsider.
