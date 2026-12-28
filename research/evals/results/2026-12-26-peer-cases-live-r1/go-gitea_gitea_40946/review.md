Important: 2, Nit: 1, Pre-existing: 0

I'd hold the merge. Opening up the routing is correct, and the 404 rules in the body match `OrgAssignment`. The problem is that both pages it opens show everything to the new viewers. The API endpoints for the same data already strip out what a non-member shouldn't see, and this PR doesn't do the same on the web side.

## Important

### A. A page now open to non-members shows data its API equivalent withholds from them

**A1. The team repositories page lists private repos the viewer can't access.** `routers/web/web.go:996-998` now lets anyone who can see the team reach `org.TeamRepositories` (`routers/web/org/teams.go:414-434`).
- That handler calls `repo_model.GetTeamRepositories` with only `TeamID` set: no `Actor`, and no per-repo permission check.
- `templates/org/team/repositories.tmpl` then renders `{{$.Org.Name}}/{{.Name}}` for every entry in `$.TeamRepos`.
- The API handler for the same data handles exactly this case. `routers/api/v1/org/team.go:556-585` sets `Actor: ctx.Doer`, calls `GetDoerRepoPermission` for each repo, and skips the repo when `!permission.HasAnyUnitAccessOrPublicAccess()`. Its comment says why: "A team's repo list is reachable by non-team-members through the team's visibility tier, so never expose repos (incl. their names) the doer cannot access."

The PR's own test shows the case:
- Team 2 (`team1` of `org3`) holds repo 3 (`models/fixtures/team_repo.yml:10-11`).
- Repo 3 is `org3/repo3` with `is_private: true` (`models/fixtures/repository.yml:65-82`).
- user5 has no access, collaboration or team row for repo 3 (`access.yml` and `collaboration.yml` list only users 2 and 4).
- In the `public` subtest, user5 GETs `/org/org3/teams/team1/repositories`, expects 200, and the page lists `org3/repo3`.

The same happens for an org member outside a `limited` team (user28 in the test): they see the names of private repos they can't open. The fix is to apply the API's filter in `TeamRepositories`. The test should also check the page body, not just the status code.

Basis: read

**A2. The team members page now shows a public team's members, which reveals private org memberships, to users outside the org.** `org.TeamMembers` (`routers/web/org/teams.go:386-411`) calls `ctx.Org.Team.LoadMembers` and renders every member. Gitea hides members of the same org from non-members in two places:
- **API:** `routers/api/v1/api.go:1857-1858` wraps `GetTeamMembers` and `GetTeamMember` in `reqOrgMembership()`, *in addition to* `reqTeamReadAccess()`. A non-org member can read a public team's metadata and repos through the API, but not its member list.
- **Web:** the org Members page goes through `FindOrgMembersOpts{Doer, OrgID, IsDoerMember: ctx.Org.IsMember}` (`services/context/org.go:160-164`), which hides concealed memberships from non-members.

The case: user5 (not in org3) opens `/org/org3/teams/team1` while `team1` is `public`. The test expects 200, and the page lists every team member, including users whose org3 membership is private. Before this PR, no route showed user5 that list.

A fix is to keep the members route behind `RequireMember: true`, or to filter members by public membership when `!ctx.Org.IsMember`. Either way, the body's line "OrgAssignment already looks the team up only among the teams the user can see" covers whether the team can be found, not what its page reveals. The body should say which data a non-member sees.

Basis: read

## Nit

- `tests/integration/org_test.go:342-369`: the test only checks status codes, so it passes with both problems above in place. Add an assertion that user5's response for the public team's repositories page doesn't contain `org3/repo3`. That would have caught A1. Basis: read

The CONTRIBUTING AI policy looks met: the body includes an `Assisted-by:` line, and there's a test.
