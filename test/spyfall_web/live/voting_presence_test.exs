defmodule SpyfallWeb.VotingPresenceTest do
  use SpyfallWeb.ConnCase
  import Phoenix.LiveViewTest
  alias Spyfall.Voting.Server, as: VotingServer

  setup do
    # Reset voting state before each test
    VotingServer.reset_voting()
    :ok
  end

  describe "online presence tracking" do
    test "shows online count on voting page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting")

      # Should show at least 1 user online (the current user)
      assert html =~ "online"
      assert html =~ "1 voters online"
      assert html =~ "animate-pulse"
    end

    test "shows online count on admin page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      # Should show 0 visitors online (admin is not counted)
      assert html =~ "online"
      assert html =~ "0 visitors online"
      assert html =~ "animate-pulse"
    end

    test "updates count when multiple users join voting page", %{conn: conn} do
      # First user
      {:ok, view1, _html} = live(conn, ~p"/voting")

      # Wait for presence to register
      Process.sleep(100)

      # Second user
      conn2 = build_conn()
      {:ok, view2, _html} = live(conn2, ~p"/voting")

      # Wait for presence update
      Process.sleep(100)

      # Both views should show 2 users online
      html1 = render(view1)
      html2 = render(view2)

      assert html1 =~ "2 voters online"
      assert html2 =~ "2 voters online"
    end

    test "updates count when users join different pages", %{conn: conn} do
      # User on voting page
      {:ok, voting_view, _html} = live(conn, ~p"/voting")

      Process.sleep(100)

      # Admin on admin page
      admin_conn = build_conn()
      {:ok, admin_view, _html} = live(admin_conn, ~p"/voting_admin")

      Process.sleep(100)

      # Admin should see 1 visitor online, voting page should see 1 voter online
      voting_html = render(voting_view)
      admin_html = render(admin_view)

      assert voting_html =~ "1 voters online"
      assert admin_html =~ "1 visitors online"
    end

    test "decrements count when user leaves", %{conn: conn} do
      # Create two connections
      {:ok, view1, _html} = live(conn, ~p"/voting")

      conn2 = build_conn()
      {:ok, view2, _html} = live(conn2, ~p"/voting")

      Process.sleep(100)

      # Both should show 2 online
      assert render(view1) =~ "2 voters online"
      assert render(view2) =~ "2 voters online"

      # Disconnect view2 by stopping it normally
      GenServer.stop(view2.pid, :normal)

      # Wait for presence to update
      Process.sleep(300)

      # View1 should now show 1 online
      assert render(view1) =~ "1 voters online"
    end

    test "handles many concurrent users", %{conn: conn} do
      # Start with one user
      {:ok, main_view, _html} = live(conn, ~p"/voting")

      Process.sleep(100)

      # Add 5 more users
      other_views =
        for _ <- 1..5 do
          new_conn = build_conn()
          {:ok, view, _html} = live(new_conn, ~p"/voting")
          view
        end

      Process.sleep(200)

      # All should show 6 users online
      assert render(main_view) =~ "6 voters online"

      for view <- other_views do
        assert render(view) =~ "6 voters online"
      end
    end

    test "online count persists across voting state changes", %{conn: conn} do
      # Create multiple connections
      {:ok, view1, _html} = live(conn, ~p"/voting")

      conn2 = build_conn()
      {:ok, view2, _html} = live(conn2, ~p"/voting")

      Process.sleep(100)

      # Both should show 2 online
      assert render(view1) =~ "2 voters online"

      # Start voting
      VotingServer.start_voting()
      Process.sleep(100)

      # Count should still be 2
      assert render(view1) =~ "2 voters online"
      assert render(view2) =~ "2 voters online"

      # Stop voting
      VotingServer.stop_voting()
      Process.sleep(100)

      # Count should still be 2
      assert render(view1) =~ "2 voters online"
      assert render(view2) =~ "2 voters online"
    end

    test "presence indicator shows on voting page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting")

      # Check for the green pulsing dot
      assert html =~ "bg-green-400"
      assert html =~ "rounded-full"
      assert html =~ "animate-pulse"
      assert html =~ "voters online"
      # Background color of the badge
      assert html =~ "bg-indigo-600"
    end

    test "presence indicator shows on admin page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      # Check for the green pulsing dot
      assert html =~ "bg-green-400"
      assert html =~ "rounded-full"
      assert html =~ "animate-pulse"
      assert html =~ "visitors online"
      # Admin badge has red background
      assert html =~ "bg-red-600"
    end

    test "presence updates during voting flow", %{conn: conn} do
      VotingServer.start_voting()

      # First user joins voting page
      {:ok, voter_view, _html} = live(conn, ~p"/voting")

      Process.sleep(100)

      # Admin joins
      admin_conn = build_conn()
      {:ok, admin_view, _html} = live(admin_conn, ~p"/voting_admin")

      Process.sleep(100)

      # Voter should see 1 voter, admin should see 1 visitor
      assert render(voter_view) =~ "1 voters online"
      assert render(admin_view) =~ "1 visitors online"

      # Voter casts a vote
      voter_view
      |> element("button", "Team Alpha")
      |> render_click()

      Process.sleep(100)

      # Count should still be 1 after voting
      assert render(voter_view) =~ "1 voters online"
      assert render(admin_view) =~ "1 visitors online"

      # Admin moves to next category
      admin_view
      |> element("button", "Next Category")
      |> render_click()

      Process.sleep(100)

      # Count should still be 1
      assert render(voter_view) =~ "1 voters online"
      assert render(admin_view) =~ "1 visitors online"
    end

    test "handles multiple connections from same session", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/voting")

      Process.sleep(100)
      assert render(view) =~ "1 voters online"

      # Create another connection from a different browser/session
      new_conn = build_conn()
      {:ok, new_view, _html} = live(new_conn, ~p"/voting")

      Process.sleep(100)

      # Should show 2 users online
      assert render(view) =~ "2 voters online"
      assert render(new_view) =~ "2 voters online"
    end

    test "admin is not counted in presence", %{conn: conn} do
      # Start with no users
      {:ok, admin_view, _html} = live(conn, ~p"/voting_admin")

      Process.sleep(100)

      # Admin should see 0 visitors
      assert render(admin_view) =~ "0 visitors online"

      # Add a voter
      voter_conn = build_conn()
      {:ok, voter_view, _html} = live(voter_conn, ~p"/voting")

      Process.sleep(100)

      # Voter should see 1 voter online (themselves)
      assert render(voter_view) =~ "1 voters online"

      # Admin should see 1 visitor online (the voter)
      assert render(admin_view) =~ "1 visitors online"

      # Add another admin
      admin_conn2 = build_conn()
      {:ok, admin_view2, _html} = live(admin_conn2, ~p"/voting_admin")

      Process.sleep(100)

      # Both admins should still see only 1 visitor
      assert render(admin_view) =~ "1 visitors online"
      assert render(admin_view2) =~ "1 visitors online"

      # Voter should still see only 1 voter
      assert render(voter_view) =~ "1 voters online"

      # Add another voter
      voter_conn2 = build_conn()
      {:ok, voter_view2, _html} = live(voter_conn2, ~p"/voting")

      Process.sleep(100)

      # Both voters should see 2 voters
      assert render(voter_view) =~ "2 voters online"
      assert render(voter_view2) =~ "2 voters online"

      # Both admins should see 2 visitors
      assert render(admin_view) =~ "2 visitors online"
      assert render(admin_view2) =~ "2 visitors online"
    end

    test "presence badge styling on voting page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting")

      # Check the badge positioning and styling
      assert html =~ "absolute -top-2 -left-2"
      assert html =~ "bg-indigo-600 text-white"
      assert html =~ "rounded-br-lg shadow-md"
      assert html =~ "px-3 py-1"
    end

    test "presence badge styling on admin page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/voting_admin")

      # Check the badge positioning and styling
      assert html =~ "absolute -top-2 -left-2 "
      assert html =~ "bg-red-600 text-white"
      assert html =~ "rounded-br-lg shadow-md"
      assert html =~ "px-3 py-1"
    end
  end
end
