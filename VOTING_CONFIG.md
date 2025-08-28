# Voting System Configuration

The voting system can be configured using environment variables to customize the teams and categories without modifying the code. These variables are read at runtime when the application starts, making them perfect for cloud deployments like CloudRun.

## Environment Variables

### VOTING_TEAMS

Sets the list of teams that visitors can vote for.

- **Format**: Comma-separated string
- **Default**: `Team Alpha, Team Beta, Team Gamma, Team Delta, Team Epsilon, Team Zeta`
- **Example**: `VOTING_TEAMS="Red Team, Blue Team, Green Team, Yellow Team"`

### VOTING_CATEGORIES

Sets the list of voting categories that will be presented in order.

- **Format**: Comma-separated string
- **Default**: `Most Creative, Best Technical Implementation, Best Design, Most Useful, People's Choice`
- **Example**: `VOTING_CATEGORIES="Best Idea, Best Execution, Most Fun, People's Choice"`

## Usage Examples

### Running with Custom Teams

```bash
VOTING_TEAMS="Engineering, Design, Product, Marketing" mix phx.server
```

### Running with Custom Categories

```bash
VOTING_CATEGORIES="Most Innovative, Best Presentation, Best Demo, Crowd Favorite" mix phx.server
```

### Running with Both Custom Teams and Categories

```bash
VOTING_TEAMS="Team 1, Team 2, Team 3, Team 4, Team 5" \
VOTING_CATEGORIES="Technical Excellence, Innovation, Design, Impact" \
mix phx.server
```

### Using a .env File

You can also create a `.env` file in your project root:

```bash
# .env
export VOTING_TEAMS="Alpha Squad, Beta Brigade, Gamma Group, Delta Division"
export VOTING_CATEGORIES="Best Overall, Most Creative, Best Technical, People's Choice"
```

Then source it before running:

```bash
source .env && mix phx.server
```

### Production Deployment

For production deployments, set these environment variables in your deployment configuration:

#### Docker

```dockerfile
ENV VOTING_TEAMS="Team A, Team B, Team C, Team D"
ENV VOTING_CATEGORIES="Innovation, Execution, Impact"
```

#### CloudRun

CloudRun reads environment variables at runtime, which works perfectly with this configuration:

1. **Using gcloud CLI:**
```bash
gcloud run deploy spyfall \
  --set-env-vars="VOTING_TEAMS=Engineering,Design,Product,Marketing" \
  --set-env-vars="VOTING_CATEGORIES=Innovation,Technical Excellence,User Experience" \
  --set-env-vars="PHX_HOST=your-app.a.run.app" \
  --set-env-vars="SECRET_KEY_BASE=your-secret-key"
```

2. **Using Cloud Console:**
   - Go to your CloudRun service
   - Click "Edit & Deploy New Revision"
   - Under "Variables & Secrets" tab
   - Add environment variables:
     - `VOTING_TEAMS`: Your comma-separated team list
     - `VOTING_CATEGORIES`: Your comma-separated category list

3. **Using service.yaml:**
```yaml
apiVersion: serving.knative.dev/v1
kind: Service
metadata:
  name: spyfall
spec:
  template:
    spec:
      containers:
      - image: gcr.io/PROJECT-ID/spyfall
        env:
        - name: VOTING_TEAMS
          value: "Frontend,Backend,Mobile,DevOps"
        - name: VOTING_CATEGORIES
          value: "Most Innovative,Best UX,Best Performance"
        - name: PHX_HOST
          value: "your-app.a.run.app"
        - name: SECRET_KEY_BASE
          valueFrom:
            secretKeyRef:
              name: app-secrets
              key: secret-key-base
```

#### Heroku

```bash
heroku config:set VOTING_TEAMS="Red Team, Blue Team, Green Team"
heroku config:set VOTING_CATEGORIES="Best Idea, Best Implementation"
```

#### Systemd

In your service file:

```ini
[Service]
Environment="VOTING_TEAMS=Squad 1, Squad 2, Squad 3"
Environment="VOTING_CATEGORIES=Technical, Creative, Useful"
```

## Important Notes

1. **Runtime Configuration**: These environment variables are read at runtime when the application starts. You can change them and restart the application without needing to recompile. This is ideal for containerized deployments like CloudRun.

2. **Whitespace Handling**: Leading and trailing whitespace in team and category names will be automatically trimmed.

3. **Empty Values**: If an environment variable is set but empty, or contains only commas, the default values will be used.

4. **Special Characters**: Team and category names can contain spaces and most special characters. Avoid using commas since they are used as delimiters.

5. **Order Matters**: Categories will be presented in the order specified. The first category will be voted on first, and so on.

## Verification

To verify your configuration is loaded correctly, you can check the application logs during startup. The Voting Server will log the configuration being used, including whether custom teams or categories are loaded from environment variables.

### CloudRun Logs

Check your configuration in CloudRun logs:
```bash
gcloud logging read "resource.type=cloud_run_revision AND resource.labels.service_name=spyfall" \
  --limit 50 \
  --format json | grep -i "voting"
```

You should see log entries like:
```
[info] Voting Server started with configuration:
[info]   Teams (4): ["Engineering", "Design", "Product", "Marketing"]
[info]   Categories (3): ["Innovation", "Technical Excellence", "User Experience"]
[info]   Using custom teams from VOTING_TEAMS environment variable
[info]   Using custom categories from VOTING_CATEGORIES environment variable
```

You can also use the Elixir console to check the current configuration:

```elixir
iex> Spyfall.Voting.Config.info()
%{
  teams: ["Team A", "Team B", "Team C"],
  teams_count: 3,
  categories: ["Best Overall", "Most Creative"],
  categories_count: 2,
  using_custom_teams: true,
  using_custom_categories: true
}
```
