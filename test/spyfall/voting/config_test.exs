defmodule Spyfall.Voting.ConfigTest do
  use ExUnit.Case
  alias Spyfall.Voting.Config

  describe "teams/0" do
    test "returns a list of teams" do
      teams = Config.teams()
      assert is_list(teams)
      assert length(teams) > 0
      assert Enum.all?(teams, &is_binary/1)
    end

    test "default teams are properly configured" do
      # This test will pass if no VOTING_TEAMS env var is set
      # or if it's set to valid teams
      teams = Config.teams()
      assert is_list(teams)

      # Teams should not be empty strings
      assert Enum.all?(teams, fn team ->
               is_binary(team) && String.trim(team) != ""
             end)
    end
  end

  describe "categories/0" do
    test "returns a list of categories" do
      categories = Config.categories()
      assert is_list(categories)
      assert length(categories) > 0
      assert Enum.all?(categories, &is_binary/1)
    end

    test "default categories are properly configured" do
      # This test will pass if no VOTING_CATEGORIES env var is set
      # or if it's set to valid categories
      categories = Config.categories()
      assert is_list(categories)

      # Categories should not be empty strings
      assert Enum.all?(categories, fn category ->
               is_binary(category) && String.trim(category) != ""
             end)
    end
  end

  describe "info/0" do
    test "returns configuration information map" do
      info = Config.info()

      assert is_map(info)
      assert Map.has_key?(info, :teams)
      assert Map.has_key?(info, :teams_count)
      assert Map.has_key?(info, :categories)
      assert Map.has_key?(info, :categories_count)
      assert Map.has_key?(info, :using_custom_teams)
      assert Map.has_key?(info, :using_custom_categories)
    end

    test "info contains valid data" do
      info = Config.info()

      assert is_list(info.teams)
      assert is_integer(info.teams_count)
      assert info.teams_count == length(info.teams)

      assert is_list(info.categories)
      assert is_integer(info.categories_count)
      assert info.categories_count == length(info.categories)

      assert is_boolean(info.using_custom_teams)
      assert is_boolean(info.using_custom_categories)
    end

    test "teams_count matches actual teams length" do
      info = Config.info()
      assert info.teams_count == length(info.teams)
      assert info.teams_count > 0
    end

    test "categories_count matches actual categories length" do
      info = Config.info()
      assert info.categories_count == length(info.categories)
      assert info.categories_count > 0
    end
  end

  describe "configuration consistency" do
    test "teams from teams/0 matches teams in info/0" do
      teams = Config.teams()
      info = Config.info()
      assert teams == info.teams
    end

    test "categories from categories/0 matches categories in info/0" do
      categories = Config.categories()
      info = Config.info()
      assert categories == info.categories
    end
  end

  describe "parsing logic" do
    # Note: These tests verify the parsing logic by checking the output format
    # Since env vars are read at compile time, we can't dynamically test different values
    # in the same test run

    test "teams are properly formatted strings" do
      teams = Config.teams()

      Enum.each(teams, fn team ->
        # No leading/trailing whitespace
        assert team == String.trim(team)
        # Not empty
        assert String.length(team) > 0
      end)
    end

    test "categories are properly formatted strings" do
      categories = Config.categories()

      Enum.each(categories, fn category ->
        # No leading/trailing whitespace
        assert category == String.trim(category)
        # Not empty
        assert String.length(category) > 0
      end)
    end
  end

  describe "expected defaults" do
    # These tests will only pass if the defaults are not overridden
    # They serve as documentation of the expected default values

    @tag :default_config
    test "default teams when no env var is set" do
      # This test assumes no VOTING_TEAMS env var is set
      # Skip this test if you're running with custom teams
      info = Config.info()

      unless info.using_custom_teams do
        expected_teams = [
          "Team Alpha",
          "Team Beta",
          "Team Gamma",
          "Team Delta",
          "Team Epsilon",
          "Team Zeta"
        ]

        assert Config.teams() == expected_teams
      end
    end

    @tag :default_config
    test "default categories when no env var is set" do
      # This test assumes no VOTING_CATEGORIES env var is set
      # Skip this test if you're running with custom categories
      info = Config.info()

      unless info.using_custom_categories do
        expected_categories = [
          "Most Creative",
          "Best Technical Implementation",
          "Best Design",
          "Most Useful",
          "People's Choice"
        ]

        assert Config.categories() == expected_categories
      end
    end
  end
end
