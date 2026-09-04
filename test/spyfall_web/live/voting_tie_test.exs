defmodule SpyfallWeb.VotingTieTest do
  use SpyfallWeb.ConnCase
  import Phoenix.LiveViewTest
  alias Spyfall.Voting.Server, as: VotingServer

  setup do
    # Reset voting state before each test
    VotingServer.reset_voting()
    :ok
  end

  describe "tied winners display" do
    test "shows multiple winners when there is a tie in voting page", %{conn: conn} do
      # Create a tie between Team Alpha and Team Beta
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Beta", "Most Creative")

      # Complete voting
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting")

      assert html =~ "Voting Complete!"
      assert html =~ "Winners"
      assert html =~ "Most Creative"
      assert html =~ "Tied Winners:"
      assert html =~ "🏆 Team Alpha"
      assert html =~ "🏆 Team Beta"
    end

    test "shows single winner when there is no tie in voting page", %{conn: conn} do
      # Team Alpha wins clearly
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor3", "Team Beta", "Most Creative")

      # Complete voting
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting")

      assert html =~ "🏆 Team Alpha"
      refute html =~ "Tied Winners:"
      refute html =~ "🏆 Team Beta"
    end

    test "shows 'No winner' when no votes cast in voting page", %{conn: conn} do
      # Complete voting without any votes
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting")

      assert html =~ "No winner"
      refute html =~ "🏆"
    end

    test "admin page shows tied winners in final results", %{conn: conn} do
      # Create ties in multiple categories
      VotingServer.start_voting()
      VotingServer.cast_vote("v1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("v2", "Team Beta", "Most Creative")
      VotingServer.next_category()

      VotingServer.start_voting()
      VotingServer.cast_vote("v3", "Team Gamma", "Best Technical Implementation")
      VotingServer.cast_vote("v4", "Team Delta", "Best Technical Implementation")
      VotingServer.cast_vote("v5", "Team Epsilon", "Best Technical Implementation")
      VotingServer.next_category()

      # Complete remaining categories
      for _ <- 3..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "🏆 Final Results 🏆"

      # Check first category tie
      assert html =~ "Most Creative"
      assert html =~ "Tied Winners:"
      assert html =~ "🥇 Team Alpha"
      assert html =~ "🥇 Team Beta"

      # Check second category with three-way tie
      assert html =~ "Best Technical Implementation"
      assert html =~ "🥇 Team Gamma"
      assert html =~ "🥇 Team Delta"
      assert html =~ "🥇 Team Epsilon"
    end

    test "admin page highlights all tied teams as leading during live voting", %{conn: conn} do
      VotingServer.start_voting()
      VotingServer.cast_vote("v1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("v2", "Team Beta", "Most Creative")
      VotingServer.cast_vote("v3", "Team Gamma", "Most Creative")

      # Create a tie between Alpha and Beta
      VotingServer.cast_vote("v4", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("v5", "Team Beta", "Most Creative")

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "Live Results: Most Creative"
      assert html =~ "(Tied: Team Alpha, Team Beta)"

      # Both tied teams should have green bars
      assert html =~ ~s(data-team="Team Alpha" data-votes="2")
      assert html =~ ~s(data-team="Team Beta" data-votes="2")
      assert html =~ "2 · 40%"
    end

    test "admin page shows single leader when no tie", %{conn: conn} do
      VotingServer.start_voting()
      VotingServer.cast_vote("v1", "Team Zeta", "Most Creative")
      VotingServer.cast_vote("v2", "Team Zeta", "Most Creative")
      VotingServer.cast_vote("v3", "Team Alpha", "Most Creative")

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "(Leading: Team Zeta)"
      refute html =~ "Tied:"
    end

    test "vote breakdown highlights all tied winners", %{conn: conn} do
      # Create a tie and complete voting
      VotingServer.start_voting()
      VotingServer.cast_vote("v1", "Team Delta", "Most Creative")
      VotingServer.cast_vote("v2", "Team Epsilon", "Most Creative")

      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      # Both tied teams should be highlighted in the breakdown
      assert html =~ ~s(data-team="Team Delta" data-votes="1")
      assert html =~ ~s(data-team="Team Epsilon" data-votes="1")
      # Check that other teams show 0 votes
      assert html =~ ~s(data-team="Team Alpha" data-votes="0")
      assert html =~ ~s(data-team="Team Beta" data-votes="0")
    end

    test "handles complex tie scenario with many teams", %{conn: conn} do
      VotingServer.start_voting()

      # Create a 4-way tie
      teams = ["Team Alpha", "Team Beta", "Team Gamma", "Team Delta"]

      for {team, i} <- Enum.with_index(teams) do
        VotingServer.cast_vote("visitor#{i}", team, "Most Creative")
      end

      # Complete voting
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting")

      assert html =~ "Tied Winners:"

      for team <- teams do
        assert html =~ "🏆 #{team}"
      end
    end

    test "real-time updates preserve tie display", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      # Initially no votes
      html = render(view)
      refute html =~ "(Leading:"
      refute html =~ "(Tied:"

      # First vote
      VotingServer.cast_vote("v1", "Team Alpha", "Most Creative")
      Process.sleep(100)
      html = render(view)
      assert html =~ "(Leading: Team Alpha)"

      # Create a tie
      VotingServer.cast_vote("v2", "Team Beta", "Most Creative")
      Process.sleep(100)
      html = render(view)
      assert html =~ "(Tied: Team Alpha, Team Beta)"

      # Break the tie
      VotingServer.cast_vote("v3", "Team Alpha", "Most Creative")
      Process.sleep(100)
      html = render(view)
      assert html =~ "(Leading: Team Alpha)"
      refute html =~ "Tied:"
    end

    test "alphabetical ordering of tied winners", %{conn: conn} do
      VotingServer.start_voting()

      # Create votes in non-alphabetical order
      VotingServer.cast_vote("v1", "Team Zeta", "Most Creative")
      VotingServer.cast_vote("v2", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("v3", "Team Gamma", "Most Creative")

      # Complete voting
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting")

      # Winners should be listed alphabetically
      assert html =~ "Tied Winners:"
      # Check that Alpha appears before Gamma and Gamma before Zeta in the HTML
      {alpha_pos, _} = :binary.match(html, "🏆 Team Alpha")
      {gamma_pos, _} = :binary.match(html, "🏆 Team Gamma")
      {zeta_pos, _} = :binary.match(html, "🏆 Team Zeta")

      assert alpha_pos < gamma_pos
      assert gamma_pos < zeta_pos
    end
  end
end
