defmodule Spyfall.Voting.RuntimeConfigTest do
  use ExUnit.Case
  alias Spyfall.Voting.Config

  describe "runtime configuration" do
    test "reads teams from Application config" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # Set custom teams in Application config
      custom_teams = ["Custom Team 1", "Custom Team 2", "Custom Team 3"]
      Application.put_env(:spyfall, :voting, Keyword.put(original_config, :teams, custom_teams))

      # Verify Config.teams() returns the custom teams
      assert Config.teams() == custom_teams

      # Restore original config
      Application.put_env(:spyfall, :voting, original_config)
    end

    test "reads categories from Application config" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # Set custom categories in Application config
      custom_categories = ["Category A", "Category B"]

      Application.put_env(
        :spyfall,
        :voting,
        Keyword.put(original_config, :categories, custom_categories)
      )

      # Verify Config.categories() returns the custom categories
      assert Config.categories() == custom_categories

      # Restore original config
      Application.put_env(:spyfall, :voting, original_config)
    end

    test "falls back to defaults when config is not set" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # Clear the voting config
      Application.delete_env(:spyfall, :voting)

      # Should return default teams
      default_teams = [
        "Team Alpha",
        "Team Beta",
        "Team Gamma",
        "Team Delta",
        "Team Epsilon",
        "Team Zeta"
      ]

      assert Config.teams() == default_teams

      # Should return default categories
      default_categories = [
        "Most Creative",
        "Best Technical Implementation",
        "Best Design",
        "Most Useful",
        "People's Choice"
      ]

      assert Config.categories() == default_categories

      # Restore original config
      if original_config != [] do
        Application.put_env(:spyfall, :voting, original_config)
      end
    end

    test "info reflects runtime configuration changes" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # Set custom config
      custom_teams = ["Runtime Team 1", "Runtime Team 2"]
      custom_categories = ["Runtime Cat 1", "Runtime Cat 2", "Runtime Cat 3"]

      Application.put_env(:spyfall, :voting,
        teams: custom_teams,
        categories: custom_categories
      )

      info = Config.info()

      assert info.teams == custom_teams
      assert info.teams_count == 2
      assert info.categories == custom_categories
      assert info.categories_count == 3
      assert info.using_custom_teams == true
      assert info.using_custom_categories == true

      # Restore original config
      Application.put_env(:spyfall, :voting, original_config)
    end

    test "can update configuration at runtime" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # First configuration
      first_teams = ["First A", "First B"]
      Application.put_env(:spyfall, :voting, teams: first_teams)
      assert Config.teams() == first_teams

      # Update configuration
      second_teams = ["Second X", "Second Y", "Second Z"]
      Application.put_env(:spyfall, :voting, teams: second_teams)
      assert Config.teams() == second_teams

      # Restore original config
      Application.put_env(:spyfall, :voting, original_config)
    end

    test "handles partial configuration" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # Set only teams, not categories
      custom_teams = ["Only Teams A", "Only Teams B"]
      Application.put_env(:spyfall, :voting, teams: custom_teams)

      assert Config.teams() == custom_teams

      # Categories should fall back to defaults
      default_categories = [
        "Most Creative",
        "Best Technical Implementation",
        "Best Design",
        "Most Useful",
        "People's Choice"
      ]

      assert Config.categories() == default_categories

      info = Config.info()
      assert info.using_custom_teams == true
      assert info.using_custom_categories == false

      # Restore original config
      Application.put_env(:spyfall, :voting, original_config)
    end

    test "configuration survives GenServer restart" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # Set custom config
      custom_teams = ["Persistent Team 1", "Persistent Team 2"]
      Application.put_env(:spyfall, :voting, teams: custom_teams)

      # Verify it's set
      assert Config.teams() == custom_teams

      # If the Voting.Server is running, restart it
      if Process.whereis(Spyfall.Voting.Server) do
        GenServer.stop(Spyfall.Voting.Server, :normal)
        # Give supervisor time to restart it
        Process.sleep(100)

        # Configuration should still be available
        assert Config.teams() == custom_teams
        assert Spyfall.Voting.Server.get_teams() == custom_teams
      end

      # Restore original config
      Application.put_env(:spyfall, :voting, original_config)
    end
  end

  describe "integration with Voting.Server" do
    test "Voting.Server uses runtime configuration" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # Set custom config
      server_teams = ["Server Team A", "Server Team B"]
      server_categories = ["Server Cat 1", "Server Cat 2"]

      Application.put_env(:spyfall, :voting,
        teams: server_teams,
        categories: server_categories
      )

      # Voting.Server should use the runtime config
      assert Spyfall.Voting.Server.get_teams() == server_teams
      assert Spyfall.Voting.Server.get_categories() == server_categories

      # Restore original config
      Application.put_env(:spyfall, :voting, original_config)
    end

    test "state reflects runtime configuration" do
      # Save original config
      original_config = Application.get_env(:spyfall, :voting, [])

      # Set custom config
      state_teams = ["State Team 1", "State Team 2", "State Team 3"]
      state_categories = ["State Category 1", "State Category 2"]

      Application.put_env(:spyfall, :voting,
        teams: state_teams,
        categories: state_categories
      )

      # Reset voting to ensure clean state
      Spyfall.Voting.Server.reset_voting()

      # Get state
      state = Spyfall.Voting.Server.get_state()

      assert state.all_teams == state_teams
      assert state.all_categories == state_categories
      assert length(state.all_teams) == 3
      assert length(state.all_categories) == 2

      # Restore original config
      Application.put_env(:spyfall, :voting, original_config)
    end
  end
end
