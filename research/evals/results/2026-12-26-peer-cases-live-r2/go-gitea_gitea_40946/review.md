I'd request changes: there is one blocking issue, a privacy leak on the team members page. Nothing else would hold the merge.

Important: 1, Nit: 1, Pre-existing: 0

## Important

### Information disclosure: concealed org members shown to outsiders

**`routers/web/web.go:996` lets anyone signed in, including people outside the org, list a public team's members. That list includes members who hid their org membership.**

The new group uses `context.OrgAssignment(context.OrgAssignmentOptions{})`. For a public team in a public org, `OrgAssignment` lets any signed-in user through (`services/context/org.go:191`, `VisibleTeamVisibilitiesFor(ctx.Org.IsMember, true)`). `org.TeamMembers` then calls `ctx.Org.Team.LoadMembers` (`routers/web/org/teams.go:396`), and `templates/org/team/members.tmpl` lists every entry in `{{range .Team.Members}}` with no check on `is_public`.

Elsewhere, Gitea hides concealed members from people outside the org, and lists team members only to org members:
- **API (closest equivalent):** `routers/api/v1/api.go:1855-1857` lets public/limited-team visibility through for `GetTeam` and `GetTeamRepos`. But it gates `GET /teams/{id}/members` and `/members/{username}` with an extra `reqOrgMembership()`. So the API never shows a team's members to someone outside the org, whatever the team's visibility.
- **Org members page:** `/org/{org}/members` filters with `FindOrgMembersOpts.PublicOnly()` (`models/organization/org.go:185`). That is true whenever the viewer is not an org member.
- **Org home page:** `templates/org/home.tmpl` shows member avatars only `{{if or $.IsOrganizationMember (call $.IsPublicMember $memberUser.ID)}}`.

**Concrete case, using the fixtures the new test already uses:**
- user4 belongs to org3 with `is_public: false` (`models/fixtures/org_user.yml:9-11`) and is on team1 (`models/fixtures/team_user.yml:16-17`).
- Set team1 to public, as `TestOrgTeamPageVisibility` does, and have user5 (not in org3) open `/org/org3/teams/team1`. The test asserts a 200 for this.
- user5 sees user4 listed. The same user5 on `/org/org3/members` does not, so the user's concealed membership is exposed.

**Ways to fix:**
- Keep RequireMember for the members page and open only `/repositories` to outsiders, matching the API's `reqOrgMembership()` on members. Or:
- Filter `Team.Members` through `IsPublicMember` when `!ctx.Org.IsMember`.

Either way, the public/outsider row of the test needs a case that pins this down.

Basis: read

## Nit

- **The PR body overstates the outsider case.** It says public teams are listed "to any signed-in user" and that the change fixes the team page "a team the teams list links to". In the web UI, the teams list (`routers/web/web.go:991`, `RequireMember: true`), the team search (`web.go:1006`) and the home-page team widget (`templates/org/home.tmpl:72`, `{{if .IsOrganizationMember}}`) are all member-only. So nothing in the web UI links an outsider to a public team page. Only the limited-team/org-member case matches what the body describes; the outsider case is new reach. The body should say which is which, and ideally point at the API (`reqTeamReadAccess`) as the precedent for the outsider tier. Basis: read

## Notes

- I checked the other points the body raises and they hold:
  - The edit, join and add/remove controls in `members.tmpl`, `repositories.tmpl` and `sidebar.tmpl` are behind `IsOrganizationOwner` or team membership.
  - The POST actions keep `RequireTeamMember`.
  - Private orgs and restricted users are forced to RequireMember (`org.go:98-102`).
  - The outer group is `reqSignIn` (`web.go:1087`).
  - Invite emails show only `{{if and .Invites $.IsOrganizationOwner}}`.
- The repositories tab lists every team repo, private ones included. That matches the API's `GetTeamRepos` under `reqTeamReadAccess`, so it is not a finding.
- The diff is a 5-line route split plus a test, so there's nothing to trim.
