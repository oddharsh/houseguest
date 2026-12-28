Important: 2, Nit: 0, Pre-existing: 0

The change is small and the routing split is right. It would be a one-line fix if the two handlers were safe to show to people outside the team, but they aren't. Both still assume the viewer is on the team or owns the org. The API versions of these same lists were hardened against exactly this case, and the web pages now skip those checks. I would not merge as is.

### Important

**Leak: private data shown to signed-in users who can see the team but aren't on it**

1. **The team repositories page lists private repos the viewer can't access.** See `routers/web/org/teams.go:424-432`.
   - **The code:** `TeamRepositories` calls `repo_model.GetTeamRepositories(ctx, &repo_model.SearchTeamRepoOptions{TeamID: ctx.Org.Team.ID})` with no `Actor` and no per-repo permission check. Every repo is passed to `TeamRepos`. `templates/org/team/repositories.tmpl` then renders `{{$.Org.Name}}/{{.Name}}` for each one.
   - **The concrete case is the PR's own test.** team1 (id 2) holds repo3 (`models/fixtures/team_repo.yml:10-11`), and repo3 is `is_private: true` (`models/fixtures/repository.yml:82`). In `TestOrgTeamPageVisibility`'s public case, user5 is outside org3 and fetches `/org/org3/teams/team1/repositories`. The test expects 200, and that page shows "org3/repo3".
   - **The API refuses this.** `routers/api/v1/org/team.go:572-585` (`GetTeamRepos`) passes `Actor: ctx.Doer` and drops every repo where `!permission.HasAnyUnitAccessOrPublicAccess()`. Its comment says the trim exists because "A team's repo list is reachable by non-team-members through the team's visibility tier, so never expose repos (incl. their names) the doer cannot access."
   - **Before this PR** the route required team membership (`RequireTeamMember: true`), so the handler never had to filter.
   - **The fix:** apply the same permission trim in the web handler, and add a test assertion that user5 does not see repo3.
   - **Limited teams leak too:** an org member who isn't on the team sees private repos they don't have access to.
   - Basis: read

2. **The team members page tells outsiders who is a hidden org member.** See `routers/web/org/teams.go:396` and `templates/org/team/members.tmpl:24-31`.
   - **The code:** `TeamMembers` loads `ctx.Org.Team.LoadMembers(ctx)`, and the template lists every member to any viewer.
   - **The concrete case:** team1 contains user4 (`models/fixtures/team_user.yml:14-17`), and user4's membership in org3 is `is_public: false` (`models/fixtures/org_user.yml:9-11`). With team1 public, user5 (outside the org) opens `/org/org3/teams/team1`, which the PR's test expects to return 200. The page lists user4, so it reveals a membership the org member chose to hide.
   - **The API refuses this.** `routers/api/v1/api.go:1856-1858` puts `GET /teams/{id}/members` behind `reqOrgMembership()`, even though the surrounding group admits non-members through `reqTeamReadAccess()`. In other words, the visibility feature (#37680) deliberately kept member lists away from non-members.
   - **The fix:** gate or filter the members list for viewers outside the org, the same way the API does (or through `IsPublicMembership`). Add a test for the outsider case.
   - Basis: read

### Notes on the body
- The claims about routing check out against `services/context/org.go:184-233`:
  - Only teams in `ctx.Org.Teams` resolve, so any other team is a 404.
  - Private orgs and restricted users get `RequireMember` forced on (lines 98-102).
  - The join/leave/edit controls in `templates/org/team/sidebar.tmpl` are limited to team members and owners.
  - The action routes keep `RequireTeamMember`.
- What the body leaves out: the two pages now show data (the repo list and the member list) to viewers that the API deliberately withholds it from. The body should say so once the fixes above are in.
