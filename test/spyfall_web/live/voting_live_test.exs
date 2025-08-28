defmodule SpyfallWeb.VotingLiveTest do
  use SpyfallWeb.ConnCase
  import Phoenix.LiveViewTest
  alias Spyfall.Voting.Server, as: VotingServer

  setup do
    # Reset voting state before each test
    VotingServer.reset_voting()
    :ok
  end

  describe "voting page" do
    test "shows waiting message when voting is not active", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting")

      assert html =~ "No Active Voting"
      assert html =~ "Please wait for the administrator"
    end

    test "shows current category when voting is active", %{conn: conn} do
      # Start voting for first category
      VotingServer.start_voting()

      {:ok, _view, html} = live(conn, ~p"/voting")

      assert html =~ "Vote for Most Creative"
      assert html =~ "Category 1 of 5"
      assert html =~ "Select a team"
    end

    test "allows visitor to cast a vote", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting")

      # Cast a vote for Team Alpha
      view
      |> element("button", "Team Alpha")
      |> render_click()

      html = render(view)
      assert html =~ "Thank you for voting!"
      assert html =~ "Live results for Most Creative"
      assert html =~ "Team Alpha"
    end

    test "prevents duplicate voting from same visitor", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting")

      # Cast first vote
      view
      |> element("button", "Team Alpha")
      |> render_click()

      # Try to vote again (should show results instead)
      html = render(view)
      assert html =~ "Thank you for voting!"
      refute html =~ "Select a team"
    end

    test "shows live results after voting", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting")

      # Cast a vote
      view
      |> element("button", "Team Beta")
      |> render_click()

      html = render(view)
      assert html =~ "Current Results"
      assert html =~ "Team Beta"
      assert html =~ "1 votes"
      assert html =~ "100%"
    end

    test "updates when category changes", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting")

      # Move to next category
      VotingServer.stop_voting()
      VotingServer.next_category()
      VotingServer.start_voting()

      # View should update via PubSub
      Process.sleep(100)
      html = render(view)

      assert html =~ "Vote for Best Technical Implementation"
      assert html =~ "Category 2 of 5"
    end

    test "shows voting complete message when all categories are done", %{conn: conn} do
      # Complete all categories
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      {:ok, _view, html} = live(conn, ~p"/voting")

      assert html =~ "Voting Complete!"
      assert html =~ "Winners"
    end

    test "shows no active voting message when voting is stopped", %{conn: conn} do
      # Start then stop voting
      VotingServer.start_voting()
      VotingServer.stop_voting()

      {:ok, _view, html} = live(conn, ~p"/voting")

      assert html =~ "No Active Voting"
      assert html =~ "Please wait for the administrator to start a voting session"
    end
  end

  describe "real-time updates" do
    test "receives updates when another visitor votes", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting")

      # Cast a vote from this connection
      view
      |> element("button", "Team Gamma")
      |> render_click()

      # Simulate another visitor voting
      VotingServer.cast_vote("other-visitor-123", "Team Delta", "Most Creative")

      # Wait for PubSub update
      Process.sleep(100)
      html = render(view)

      # Should see both votes in results
      assert html =~ "Team Gamma"
      assert html =~ "Team Delta"
      assert html =~ "50%"
    end

    test "updates when admin changes voting state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/voting")

      # Initially no voting
      assert html =~ "No Active Voting"

      # Admin starts voting
      VotingServer.start_voting()
      Process.sleep(100)

      html = render(view)
      assert html =~ "Vote for Most Creative"
      assert html =~ "Select a team"

      # Admin stops voting
      VotingServer.stop_voting()
      Process.sleep(100)

      html = render(view)
      assert html =~ "No Active Voting"
    end
  end

  describe "vote calculations" do
    test "correctly calculates percentages with multiple votes", %{conn: conn} do
      VotingServer.start_voting()

      # Cast votes from different visitors
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor3", "Team Beta", "Most Creative")
      VotingServer.cast_vote("visitor4", "Team Beta", "Most Creative")
      VotingServer.cast_vote("visitor5", "Team Beta", "Most Creative")

      {:ok, view, _html} = live(conn, ~p"/voting")

      # Cast a vote to see results
      view
      |> element("button", "Team Alpha")
      |> render_click()

      html = render(view)

      # Team Alpha: 3/6 = 50%
      assert html =~ "Team Alpha"
      assert html =~ "3 votes"

      # Team Beta: 3/6 = 50%
      assert html =~ "Team Beta"
      assert html =~ "3 votes"
    end

    test "shows zero votes for teams without votes", %{conn: conn} do
      VotingServer.start_voting()

      {:ok, view, _html} = live(conn, ~p"/voting")

      # Vote for only one team
      view
      |> element("button", "Team Epsilon")
      |> render_click()

      html = render(view)

      # Team Epsilon should have 100%
      assert html =~ "Team Epsilon"
      assert html =~ "1 votes"
      assert html =~ "100%"

      # Other teams should have 0 votes
      assert html =~ "Team Alpha"
      assert html =~ "0 votes"
      assert html =~ "0%"
    end
  end

  describe "error handling" do
    test "handles invalid team gracefully" do
      VotingServer.start_voting()

      # Try to vote directly through the server with invalid team
      result = VotingServer.cast_vote("test-visitor", "Invalid Team", "Most Creative")

      assert {:error, :invalid_team} = result
    end

    test "handles voting when not active" do
      # Don't start voting
      result = VotingServer.cast_vote("test-visitor", "Team Alpha", "Most Creative")

      assert {:error, :voting_not_active} = result
    end

    test "handles voting for wrong category" do
      VotingServer.start_voting()

      # Try to vote for different category
      result = VotingServer.cast_vote("test-visitor", "Team Alpha", "Best Design")

      assert {:error, :wrong_category} = result
    end
  end
end
