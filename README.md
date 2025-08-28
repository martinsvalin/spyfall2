# Spyfall

To start your Phoenix server:

  * Run `mix setup` to install and setup dependencies
  * Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

## Voting System

This application includes a live voting system for hackweek or similar events. It allows:

- **Visitors** to vote for teams in different categories at `/voting`
- **Admins** to control the voting process at `/voting_admin`
- Real-time updates showing live results
- Proper handling of tied winners
- Online visitor count display

### Configuration

The voting system can be customized using environment variables:

#### VOTING_TEAMS
Sets the list of teams that can be voted for (comma-separated).

Default: `Team Alpha, Team Beta, Team Gamma, Team Delta, Team Epsilon, Team Zeta`

Example:
```bash
VOTING_TEAMS="Red Team, Blue Team, Green Team, Yellow Team" mix phx.server
```

#### VOTING_CATEGORIES
Sets the voting categories presented in order (comma-separated).

Default: `Most Creative, Best Technical Implementation, Best Design, Most Useful, People's Choice`

Example:
```bash
VOTING_CATEGORIES="Best Idea, Best Execution, Most Fun" mix phx.server
```

#### Using Both
```bash
VOTING_TEAMS="Engineering, Design, Product" \
VOTING_CATEGORIES="Innovation, Impact, Presentation" \
mix phx.server
```

**Note:** These are runtime configurations. They're read when the application starts, so you only need to restart the app after changing them (no recompilation needed). This is ideal for cloud deployments like CloudRun.

For detailed configuration options, see [VOTING_CONFIG.md](VOTING_CONFIG.md).

### Features

- **Live Voting:** Visitors can vote once per category
- **Admin Controls:** Start/stop voting, progress through categories
- **Real-time Results:** See votes update live with percentage bars
- **Tie Handling:** Multiple winners displayed when teams have equal votes
- **Visitor Tracking:** Shows number of active voters (admins not counted)
- **Final Summary:** Complete results showing all category winners

Ready to run in production? Please [check our deployment guides](https://hexdocs.pm/phoenix/deployment.html).

## Learn more

  * Official website: https://www.phoenixframework.org/
  * Guides: https://hexdocs.pm/phoenix/overview.html
  * Docs: https://hexdocs.pm/phoenix
  * Forum: https://elixirforum.com/c/phoenix-forum
  * Source: https://github.com/phoenixframework/phoenix
