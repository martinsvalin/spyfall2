defmodule SpyfallWeb.VotingAdminLiveTest do
  use SpyfallWeb.ConnCase
  import Phoenix.LiveViewTest
  alias Spyfall.Voting.Server, as: VotingServer

  setup do
    # Reset voting state before each test
    VotingServer.reset_voting()
    :ok
  end

  describe "admin dashboard" do
    test "displays initial state with controls", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "Voting Admin Dashboard"
      assert html =~ "Controls"
      assert html =~ "Start Voting"
      assert html =~ "Next Category"
      assert html =~ "Reset All"
      assert html =~ "Status: Inactive"
    end

    test "shows current status section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "Current Status"
      assert html =~ "Current Category"
      assert html =~ "Most Creative"
      assert html =~ "Progress"
      assert html =~ "1 / 5"
      assert html =~ "Total Votes"
      assert html =~ "0"
    end

    test "shows category progress", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "Category Progress"
      assert html =~ "Most Creative"
      assert html =~ "Best Technical Implementation"
      assert html =~ "Best Design"
      assert html =~ "Most Useful"
      assert html =~ "People&#39;s Choice"
    end
  end

  describe "voting controls" do
    test "can start voting", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      view
      |> element("button", "Start Voting")
      |> render_click()

      html = render(view)
      assert html =~ "Stop Voting"
      assert html =~ "Status: Active"
      refute html =~ "Start Voting"
    end

    test "can stop voting", %{conn: conn} do
      VotingServer.start_voting()
      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      view
      |> element("button", "Stop Voting")
      |> render_click()

      html = render(view)
      assert html =~ "Start Voting"
      assert html =~ "Status: Inactive"
      refute html =~ "Stop Voting"
    end

    test "can move to next category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      view
      |> element("button", "Next Category")
      |> render_click()

      html = render(view)
      assert html =~ "Best Technical Implementation"
      assert html =~ "2 / 5"
    end

    test "can reset all voting", %{conn: conn} do
      # Set up some votes
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.next_category()

      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      view
      |> element("button", "Reset All")
      |> render_click()

      html = render(view)
      assert html =~ "Most Creative"
      assert html =~ "1 / 5"
      assert html =~ "Total Votes"
      assert html =~ "0"
    end

    test "shows voting complete after all categories", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      # Go through all categories
      for _ <- 1..5 do
        view
        |> element("button", "Next Category")
        |> render_click()
      end

      html = render(view)
      assert html =~ "✓ All voting complete!"
      assert html =~ "Reset All Voting"
      assert html =~ "Final Results"
    end
  end

  describe "live results" do
    test "shows live voting results", %{conn: conn} do
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Beta", "Most Creative")
      VotingServer.cast_vote("visitor3", "Team Beta", "Most Creative")

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "Live Results: Most Creative"
      assert html =~ ~s(data-team="Team Alpha" data-votes="1")
      assert html =~ "1 · 33%"
      assert html =~ ~s(data-team="Team Beta" data-votes="2")
      assert html =~ "2 · 67%"
      assert html =~ "(Leading: Team Beta)"
    end

    test "updates results in real-time", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      # Initial state - no votes
      html = render(view)
      assert html =~ "Total Votes"
      assert html =~ "0"

      # Cast a vote
      VotingServer.cast_vote("visitor1", "Team Gamma", "Most Creative")
      Process.sleep(100)

      html = render(view)
      assert html =~ ~s(data-team="Team Gamma" data-votes="1")
      assert html =~ "1 · 100%"
      assert html =~ "Total Votes"

      # Cast another vote
      VotingServer.cast_vote("visitor2", "Team Delta", "Most Creative")
      Process.sleep(100)

      html = render(view)
      assert html =~ "Team Delta"
      assert html =~ "50%"
    end

    test "highlights leading team", %{conn: conn} do
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Epsilon", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Epsilon", "Most Creative")
      VotingServer.cast_vote("visitor3", "Team Zeta", "Most Creative")

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "(Leading: Team Epsilon)"
    end

    test "shows no results when voting hasn't started", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "Most Creative"
      assert html =~ "Total Votes"
      assert html =~ "0"
    end
  end

  describe "category progress tracking" do
    test "marks completed categories", %{conn: conn} do
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.next_category()

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      # First category should be marked complete with checkmark
      assert html =~ "✓"
      # for first category
      assert html =~ "1 votes"

      # Current category should be highlighted
      assert html =~ "Best Technical Implementation"
      assert html =~ "2 / 5"
    end

    test "shows pending for future categories", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      # Future categories should show as pending
      assert html =~ "Pending"
    end
  end

  describe "final results summary" do
    test "shows winners for all categories", %{conn: conn} do
      # Set up votes for different categories
      VotingServer.start_voting()
      VotingServer.cast_vote("v1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("v2", "Team Alpha", "Most Creative")
      VotingServer.next_category()

      VotingServer.start_voting()
      VotingServer.cast_vote("v3", "Team Beta", "Best Technical Implementation")
      VotingServer.next_category()

      VotingServer.start_voting()
      VotingServer.cast_vote("v4", "Team Gamma", "Best Design")
      VotingServer.next_category()

      VotingServer.start_voting()
      VotingServer.cast_vote("v5", "Team Delta", "Most Useful")
      VotingServer.next_category()

      VotingServer.start_voting()
      VotingServer.cast_vote("v6", "Team Epsilon", "People's Choice")
      VotingServer.cast_vote("v7", "Team Epsilon", "People's Choice")
      VotingServer.cast_vote("v8", "Team Epsilon", "People's Choice")
      VotingServer.next_category()

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      assert html =~ "🏆 Final Results 🏆"
      assert html =~ "Most Creative"
      assert html =~ "Team Alpha"
      assert html =~ "Best Technical Implementation"
      assert html =~ "Team Beta"
      assert html =~ "Best Design"
      assert html =~ "Team Gamma"
      assert html =~ "Most Useful"
      assert html =~ "Team Delta"
      assert html =~ "People&#39;s Choice"
      assert html =~ "Team Epsilon"
    end

    test "shows vote breakdown in final results", %{conn: conn} do
      # Complete all voting
      for category <- VotingServer.get_categories() do
        VotingServer.start_voting()
        VotingServer.cast_vote("v1", "Team Alpha", category)
        VotingServer.cast_vote("v2", "Team Beta", category)
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      # Should show vote counts for each team in each category
      assert html =~ ~s(data-team="Team Alpha" data-votes="1")
      assert html =~ ~s(data-team="Team Beta" data-votes="1")
      assert html =~ "Total votes: 2"
    end

    test "allows reset after completion", %{conn: conn} do
      # Complete all categories
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      view
      |> element("button", "Reset All Voting")
      |> render_click()

      html = render(view)
      assert html =~ "Most Creative"
      assert html =~ "1 / 5"
      refute html =~ "Final Results"
    end
  end

  describe "real-time synchronization" do
    test "updates when votes are cast from voting page", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      # Simulate vote from voting page
      VotingServer.cast_vote("visitor-from-voting", "Team Zeta", "Most Creative")
      Process.sleep(100)

      html = render(view)
      assert html =~ ~s(data-team="Team Zeta" data-votes="1")
      assert html =~ "1 · 100%"
      assert html =~ "Total Votes"
    end

    test "multiple admin views stay synchronized", %{conn: conn} do
      {:ok, view1, _html} = live(conn, ~p"/voting_admin")
      {:ok, view2, _html} = live(build_conn(), ~p"/voting_admin")

      # Start voting from first view
      view1
      |> element("button", "Start Voting")
      |> render_click()

      Process.sleep(100)

      # Both views should show active status
      html1 = render(view1)
      html2 = render(view2)

      assert html1 =~ "Status: Active"
      assert html2 =~ "Status: Active"
    end
  end

  describe "error handling" do
    test "prevents starting voting when complete", %{conn: conn} do
      # Complete all categories
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      # Should not show start voting button
      refute html =~ "Start Voting"
      assert html =~ "Reset All Voting"
    end

    test "handles rapid control clicks gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/voting_admin")

      # Rapid start/stop clicks
      for _ <- 1..5 do
        view
        |> element("button", "Start Voting")
        |> render_click()

        view
        |> element("button", "Stop Voting")
        |> render_click()
      end

      html = render(view)
      assert html =~ "Status: Inactive"
      assert html =~ "Start Voting"
    end
  end
end
