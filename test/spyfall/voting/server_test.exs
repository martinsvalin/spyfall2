defmodule Spyfall.Voting.ServerTest do
  use ExUnit.Case
  alias Spyfall.Voting.Server, as: VotingServer

  setup do
    # Reset voting state before each test
    VotingServer.reset_voting()
    :ok
  end

  describe "tied winners" do
    test "returns all teams when tied for first place" do
      VotingServer.start_voting()

      # Create a tie between Team Alpha and Team Beta
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Beta", "Most Creative")

      # Move to completion to calculate winners
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      state = VotingServer.get_state()
      winners = state.winners["Most Creative"]

      assert is_list(winners)
      assert "Team Alpha" in winners
      assert "Team Beta" in winners
      assert length(winners) == 2
    end

    test "returns single winner when no tie" do
      VotingServer.start_voting()

      # Team Alpha gets more votes
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor3", "Team Beta", "Most Creative")

      # Move to completion
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      state = VotingServer.get_state()
      winners = state.winners["Most Creative"]

      assert winners == ["Team Alpha"]
    end

    test "handles three-way tie" do
      VotingServer.start_voting()

      # Create a three-way tie
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Beta", "Most Creative")
      VotingServer.cast_vote("visitor3", "Team Gamma", "Most Creative")

      # Move to completion
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      state = VotingServer.get_state()
      winners = state.winners["Most Creative"]

      assert length(winners) == 3
      assert "Team Alpha" in winners
      assert "Team Beta" in winners
      assert "Team Gamma" in winners
      # Should be sorted alphabetically
      assert winners == ["Team Alpha", "Team Beta", "Team Gamma"]
    end

    test "returns empty list when no votes cast" do
      # Don't cast any votes

      # Move to completion
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      state = VotingServer.get_state()
      winners = state.winners["Most Creative"]

      assert winners == []
    end

    test "handles ties in multiple categories" do
      # First category - tie
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Delta", "Most Creative")
      VotingServer.cast_vote("visitor2", "Team Epsilon", "Most Creative")
      VotingServer.next_category()

      # Second category - single winner
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor3", "Team Alpha", "Best Technical Implementation")
      VotingServer.cast_vote("visitor4", "Team Alpha", "Best Technical Implementation")
      VotingServer.cast_vote("visitor5", "Team Beta", "Best Technical Implementation")
      VotingServer.next_category()

      # Third category - another tie
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor6", "Team Gamma", "Best Design")
      VotingServer.cast_vote("visitor7", "Team Zeta", "Best Design")

      # Move to completion
      for _ <- 3..5 do
        VotingServer.next_category()
      end

      state = VotingServer.get_state()

      # Check first category tie
      assert length(state.winners["Most Creative"]) == 2
      assert "Team Delta" in state.winners["Most Creative"]
      assert "Team Epsilon" in state.winners["Most Creative"]

      # Check second category single winner
      assert state.winners["Best Technical Implementation"] == ["Team Alpha"]

      # Check third category tie
      assert length(state.winners["Best Design"]) == 2
      assert "Team Gamma" in state.winners["Best Design"]
      assert "Team Zeta" in state.winners["Best Design"]
    end

    test "tie-breaking with many votes" do
      VotingServer.start_voting()

      # Team Alpha: 5 votes
      for i <- 1..5 do
        VotingServer.cast_vote("visitor_alpha_#{i}", "Team Alpha", "Most Creative")
      end

      # Team Beta: 5 votes
      for i <- 1..5 do
        VotingServer.cast_vote("visitor_beta_#{i}", "Team Beta", "Most Creative")
      end

      # Team Gamma: 3 votes
      for i <- 1..3 do
        VotingServer.cast_vote("visitor_gamma_#{i}", "Team Gamma", "Most Creative")
      end

      # Move to completion
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      state = VotingServer.get_state()
      winners = state.winners["Most Creative"]

      # Only Alpha and Beta should be winners (both have 5 votes)
      assert length(winners) == 2
      assert "Team Alpha" in winners
      assert "Team Beta" in winners
      refute "Team Gamma" in winners
    end
  end

  describe "get_state" do
    test "includes winners when voting is complete" do
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")

      # Complete all categories
      for _ <- 1..5 do
        VotingServer.next_category()
      end

      state = VotingServer.get_state()

      assert state.voting_complete == true
      assert Map.has_key?(state, :winners)
      assert is_map(state.winners)
    end

    test "does not include winners when voting is not complete" do
      VotingServer.start_voting()
      VotingServer.cast_vote("visitor1", "Team Alpha", "Most Creative")

      state = VotingServer.get_state()

      assert state.voting_complete == false
      assert state.winners == %{}
    end
  end

  describe "voting flow" do
    test "complete voting cycle with ties" do
      categories = VotingServer.get_categories()

      # Go through each category
      for {category, index} <- Enum.with_index(categories) do
        VotingServer.start_voting()

        # Alternate between ties and single winners
        if rem(index, 2) == 0 do
          # Create a tie
          VotingServer.cast_vote("visitor_#{index}_1", "Team Alpha", category)
          VotingServer.cast_vote("visitor_#{index}_2", "Team Beta", category)
        else
          # Single winner
          VotingServer.cast_vote("visitor_#{index}_3", "Team Gamma", category)
          VotingServer.cast_vote("visitor_#{index}_4", "Team Gamma", category)
          VotingServer.cast_vote("visitor_#{index}_5", "Team Delta", category)
        end

        VotingServer.stop_voting()
        VotingServer.next_category()
      end

      state = VotingServer.get_state()
      assert state.voting_complete == true

      # Verify alternating pattern of ties and single winners
      for {category, index} <- Enum.with_index(categories) do
        winners = state.winners[category]

        if rem(index, 2) == 0 do
          # Should be a tie
          assert length(winners) == 2
        else
          # Should be single winner
          assert length(winners) == 1
          assert winners == ["Team Gamma"]
        end
      end
    end
  end
end
