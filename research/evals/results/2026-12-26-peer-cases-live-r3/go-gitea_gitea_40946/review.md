I wouldn't merge this as it stands. Both findings below come from the same gap: the PR moves the two team pages out of the team-member-only group, but neither handler applies the per-viewer filters that the API's versions of these endpoints use. I read the code and fixtures but ran nothing; the PR's test only checks status codes, so it passes while these leaks are present.

Important: 2, Nit: 0, Pre-existing: 0

## Important

### Bug class: a newly opened read path skips the per-viewer filter its API equivalent applies

**1. `/org/{org}/teams/{team}/repositories` now lists private repos the viewer can't access.**
- `routers/web/web.go:996` moves `org.TeamRepositories` into a group using `OrgAssignment(OrgAssignmentOptions{})`. Non-team org members can now open limited teams, and any signed-in user can open public teams.
- The handler at `routers/web/org/teams.go:424-426` calls `repo_model.GetTeamRepositories(ctx, &SearchTeamRepoOptions{TeamID: ...})` with no `Actor`. With a nil actor, `models/repo/repo_list.go:824-828` `DoerTokenRepoCond` returns an empty condition, so nothing gets filtered out.
- `templates/org/team/repositories.tmpl` then prints `{{$.Org.Name}}/{{.Name}}` for each repo.
- **Peer:** the API version of this page, `routers/api/v1/org/team.go:558-586` `GetTeamRepos`, sets `Actor: ctx.Doer`, calls `GetDoerRepoPermission` on each repo, and drops it unless `permission.HasAnyUnitAccessOrPublicAccess()`. A comment there gives the reason: "A team's repo list is reachable by non-team-members through the team's visibility tier, so never expose repos (incl. their names) the doer cannot access."
- **Concrete case, from fixtures:**
  - team1 (id 2, org3) holds repo 3 (`models/fixtures/team_repo.yml:10-11`).
  - repo 3 is `org3/repo3` with `is_private: true` (`models/fixtures/repository.yml:65-82`).
  - With team1 set to public, user5 (not in org3) gets 200 on `/org/org3/teams/team1/repositories`, and the page shows `org3/repo3`.
- The new `TestOrgTeamPageVisibility` asserts that exact 200 and never checks what the page contains.

Basis: read

**2. `/org/{org}/teams/{team}` now shows people's hidden org membership to non-members.**
- `routers/web/web.go:995` makes `org.TeamMembers` reachable the same way.
- The handler (`routers/web/org/teams.go:396`) calls `ctx.Org.Team.LoadMembers` and `templates/org/team/members.tmpl` lists every member. It doesn't check `is_public` or whether the viewer is in the org.
- **Peers:**
  - The web org members page `routers/web/org/members.go:36-50` sets `IsDoerMember` and `PublicOnly()` (`models/organization/org.go:184-186`), so non-members only see members who made their membership public.
  - The API team members endpoint is gated with `reqOrgMembership()` at `routers/api/v1/api.go:1858-1859` (`m.Get("", reqOrgMembership(), org.GetTeamMembers)`), even though the surrounding group already allows `reqTeamReadAccess`. So the API deliberately limits team member lists to org members, even for public teams.
- **Concrete case, from fixtures:**
  - user4 is in org3 with `is_public: false` (`models/fixtures/org_user.yml:8-11`) and is on team1 (`models/fixtures/team_user.yml:16-17`).
  - With team1 public, user5 opens `/org/org3/teams/team1` and sees user4 listed.
  - On `/org/org3/members`, user5 would not see user4.
- The body says the change only "opens the page", but it never mentions that it bypasses member privacy this way.

Basis: read

## Suggested direction (not a finding)
To bring the web pages in line with the API:
- `TeamRepositories`: pass `Actor: ctx.Doer` and apply the same per-repo permission filter as `GetTeamRepos`.
- `TeamMembers`: either limit the members tab to org members, as the API does, or filter by `is_public` for non-members.
- Test: assert that `org3/repo3` and `user4` don't appear in the page body for user5.

The CONTRIBUTING AI disclosure rule is met by the `Assisted-by:` line in the body.
