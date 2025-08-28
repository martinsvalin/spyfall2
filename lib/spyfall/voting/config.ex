defmodule Spyfall.Voting.Config do
  @moduledoc """
  Configuration for the voting system.
  Reads teams and categories from runtime configuration set in config/runtime.exs.
  """

  @default_teams [
    "Team Alpha",
    "Team Beta",
    "Team Gamma",
    "Team Delta",
    "Team Epsilon",
    "Team Zeta"
  ]

  @default_categories [
    "Most Creative",
    "Best Technical Implementation",
    "Best Design",
    "Most Useful",
    "People's Choice"
  ]

  @doc """
  Returns the list of teams for voting.
  Can be overridden with VOTING_TEAMS environment variable (comma-separated).

  ## Examples

      iex> Spyfall.Voting.Config.teams()
      ["Team Alpha", "Team Beta", "Team Gamma", "Team Delta", "Team Epsilon", "Team Zeta"]

      # With VOTING_TEAMS="Red Team, Blue Team, Green Team"
      iex> Spyfall.Voting.Config.teams()
      ["Red Team", "Blue Team", "Green Team"]
  """
  def teams do
    Application.get_env(:spyfall, :voting, [])
    |> Keyword.get(:teams, @default_teams)
  end

  @doc """
  Returns the list of voting categories.
  Can be overridden with VOTING_CATEGORIES environment variable (comma-separated).

  ## Examples

      iex> Spyfall.Voting.Config.categories()
      ["Most Creative", "Best Technical Implementation", "Best Design", "Most Useful", "People's Choice"]

      # With VOTING_CATEGORIES="Best Idea, Best Execution, Most Fun"
      iex> Spyfall.Voting.Config.categories()
      ["Best Idea", "Best Execution", "Most Fun"]
  """
  def categories do
    Application.get_env(:spyfall, :voting, [])
    |> Keyword.get(:categories, @default_categories)
  end

  @doc """
  Returns configuration information as a map.
  """
  def info do
    current_teams = teams()
    current_categories = categories()

    %{
      teams: current_teams,
      teams_count: length(current_teams),
      categories: current_categories,
      categories_count: length(current_categories),
      using_custom_teams: current_teams != @default_teams,
      using_custom_categories: current_categories != @default_categories
    }
  end
end
