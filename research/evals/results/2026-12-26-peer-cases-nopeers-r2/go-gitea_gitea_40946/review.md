Important: 1, Nit: 0, Pre-existing: 0

## Important

### Authorization mismatch: the web team page now shows team members to people outside the org, which the API refuses

**`routers/web/web.go:995-999`**: the new `OrgAssignment(context.OrgAssignmentOptions{})` group lets any signed-in user open the page of a `public` team, including users who aren't in the org. `/org/{org}/teams/{team}` is `org.TeamMembers`. That handler loads every member (`routers/web/org/teams.go:396`, `ctx.Org.Team.LoadMembers(ctx)`), and the template lists them all with no permission check (`templates/org/team/members.tmpl:25`, `{{range .Team.Members}}`).

The API serves the same data and draws the line elsewhere. Team metadata and repos are open to anyone the visibility tier admits (`reqTeamReadAccess`, `routers/api/v1/api.go:1854-1865`). The member list carries an extra gate on top of that:

```
routers/api/v1/api.go:1857:  m.Get("", reqOrgMembership(), org.GetTeamMembers)
routers/api/v1/api.go:1858:  m.Combo("/{username}").Get(reqOrgMembership(), org.GetTeamMember)
```

The comment at `api.go:538-540` describes visibility admission as covering only the team's "metadata". So under the rules from #37680 as the API applies them, a `public` team shows its existence, settings and repos to outsiders, but not its members.

**Case:** the PR's own test does this. In `TestOrgTeamPageVisibility`, with team1 set to `api.VisibleTypePublic`, it expects `outsider` (user5, not in org3) to get `http.StatusOK` on `/org/org3/teams/team1`. That page renders the full member list of team1. The same user calling `GET /api/v1/teams/2/members` gets 404 from `reqOrgMembership`.

This also bypasses concealed org membership. The org members page passes `IsDoerMember: ctx.Org.IsMember` (`services/context/org.go:160-164`) so that non-members don't see members who hid their membership. The team page doesn't filter at all, so any team member who hid their org3 membership is now visible to user5.

The body says the change only lets users "open the page of a team the user can see" and never mentions that the member list goes to non-members. To fix it, either restrict `/teams/{team}` to org members when the viewer isn't on the team (the `limited` case still works), or hide the member list from non-org-members as the API does. Add a test case that shows user5 can't see team1's members.

Basis: read. Every step is quoted above. The one exception is the concealed-member sub-point: I didn't open how `CountOrgMembers`/`FindOrgMembers` apply `IsDoerMember`, so that part alone is argued. The main finding doesn't depend on it.

## Notes (not findings)

- **Repositories tab:** an outsider sees all of a public team's repos, including private repo names. This matches the API: `GetTeamRepos` sits under `reqTeamReadAccess` alone, and its `Actor` only applies `DoerTokenRepoCond` (`models/repo/repo_list.go:824-829`), which filters for public-only tokens and nothing else. That's parity, so I'm not holding the PR over it.
- **Anonymous users:** they still get 404. `ctx.Org.Teams` stays nil when not signed in (`services/context/org.go:177-197`), so the team lookup fails at line 214 before the `ctx.Doer.ID` dereference at line 223.
- **Controls on the page:** join, edit, invite and remove are all gated on `IsOrganizationOwner` or team membership in the templates, as the body says. The POST routes keep `RequireTeamMember`.
- **AI disclosure:** the body has the `Assisted-by:` line, which satisfies CONTRIBUTING item 4.

I wouldn't merge this until the member-list exposure is fixed or explicitly justified.
