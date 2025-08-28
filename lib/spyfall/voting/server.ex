defmodule Spyfall.Voting.Server do
  use GenServer
  require Logger

  @teams [
    "Team Alpha",
    "Team Beta",
    "Team Gamma",
    "Team Delta",
    "Team Epsilon",
    "Team Zeta"
  ]

  @categories [
    "Most Creative",
    "Best Technical Implementation",
    "Best Design",
    "Most Useful",
    "People's Choice"
  ]

  # Client API

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def get_state do
    GenServer.call(__MODULE__, :get_state)
  end

  def cast_vote(visitor_id, team, category) do
    GenServer.call(__MODULE__, {:cast_vote, visitor_id, team, category})
  end

  def start_voting do
    GenServer.call(__MODULE__, :start_voting)
  end

  def stop_voting do
    GenServer.call(__MODULE__, :stop_voting)
  end

  def next_category do
    GenServer.call(__MODULE__, :next_category)
  end

  def reset_voting do
    GenServer.call(__MODULE__, :reset_voting)
  end

  def get_teams do
    @teams
  end

  def get_categories do
    @categories
  end

  def has_visitor_voted?(visitor_id, category) do
    GenServer.call(__MODULE__, {:has_visitor_voted, visitor_id, category})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      current_category_index: 0,
      voting_active: false,
      # %{category => %{team => count}}
      votes: %{},
      # %{category => MapSet.new([visitor_id])}
      visitor_votes: %{},
      voting_complete: false
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    current_category =
      if state.voting_complete do
        nil
      else
        Enum.at(@categories, state.current_category_index)
      end

    response = %{
      current_category: current_category,
      current_category_index: state.current_category_index,
      voting_active: state.voting_active,
      votes: format_votes(state.votes),
      all_categories: @categories,
      all_teams: @teams,
      voting_complete: state.voting_complete,
      winners:
        if state.voting_complete do
          calculate_winners(state.votes)
        else
          %{}
        end
    }

    {:reply, response, state}
  end

  @impl true
  def handle_call({:cast_vote, visitor_id, team, category}, _from, state) do
    current_category = Enum.at(@categories, state.current_category_index)

    cond do
      not state.voting_active ->
        {:reply, {:error, :voting_not_active}, state}

      category != current_category ->
        {:reply, {:error, :wrong_category}, state}

      team not in @teams ->
        {:reply, {:error, :invalid_team}, state}

      has_already_voted?(state, visitor_id, category) ->
        {:reply, {:error, :already_voted}, state}

      true ->
        new_state = record_vote(state, visitor_id, team, category)
        broadcast_update()
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:start_voting, _from, state) do
    if state.voting_complete do
      {:reply, {:error, :voting_complete}, state}
    else
      new_state = %{state | voting_active: true}
      broadcast_update()
      {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:stop_voting, _from, state) do
    new_state = %{state | voting_active: false}
    broadcast_update()
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:next_category, _from, state) do
    next_index = state.current_category_index + 1

    new_state =
      if next_index >= length(@categories) do
        %{state | voting_complete: true, voting_active: false}
      else
        %{state | current_category_index: next_index, voting_active: false}
      end

    broadcast_update()
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:reset_voting, _from, _state) do
    new_state = %{
      current_category_index: 0,
      voting_active: false,
      votes: %{},
      visitor_votes: %{},
      voting_complete: false
    }

    broadcast_update()
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:has_visitor_voted, visitor_id, category}, _from, state) do
    result = has_already_voted?(state, visitor_id, category)
    {:reply, result, state}
  end

  # Private Functions

  defp has_already_voted?(state, visitor_id, category) do
    case Map.get(state.visitor_votes, category) do
      nil -> false
      visitors -> MapSet.member?(visitors, visitor_id)
    end
  end

  defp record_vote(state, visitor_id, team, category) do
    # Update votes count
    category_votes = Map.get(state.votes, category, %{})
    team_votes = Map.get(category_votes, team, 0)
    updated_category_votes = Map.put(category_votes, team, team_votes + 1)
    updated_votes = Map.put(state.votes, category, updated_category_votes)

    # Track visitor vote
    category_visitors = Map.get(state.visitor_votes, category, MapSet.new())
    updated_visitors = MapSet.put(category_visitors, visitor_id)
    updated_visitor_votes = Map.put(state.visitor_votes, category, updated_visitors)

    %{state | votes: updated_votes, visitor_votes: updated_visitor_votes}
  end

  defp format_votes(votes) do
    Enum.reduce(votes, %{}, fn {category, category_votes}, acc ->
      formatted_category_votes =
        Enum.reduce(@teams, %{}, fn team, team_acc ->
          Map.put(team_acc, team, Map.get(category_votes, team, 0))
        end)

      Map.put(acc, category, formatted_category_votes)
    end)
  end

  defp calculate_winners(votes) do
    Enum.reduce(@categories, %{}, fn category, acc ->
      category_votes = Map.get(votes, category, %{})

      winners =
        if map_size(category_votes) > 0 do
          max_votes = category_votes |> Map.values() |> Enum.max()

          category_votes
          |> Enum.filter(fn {_team, count} -> count == max_votes end)
          |> Enum.map(fn {team, _count} -> team end)
          |> Enum.sort()
        else
          []
        end

      Map.put(acc, category, winners)
    end)
  end

  defp broadcast_update do
    Phoenix.PubSub.broadcast(Spyfall.PubSub, "voting:updates", :state_updated)
  end
end
