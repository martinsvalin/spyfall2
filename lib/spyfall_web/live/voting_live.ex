defmodule SpyfallWeb.VotingLive do
  use SpyfallWeb, :live_view
  alias Spyfall.Voting.Server, as: VotingServer
  alias SpyfallWeb.Presence

  @impl true
  def mount(%{"category" => category}, session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Spyfall.PubSub, "voting:updates")
      Phoenix.PubSub.subscribe(Spyfall.PubSub, "voting:presence")

      # Track this user's presence
      {:ok, _} =
        Presence.track(self(), "voting:presence", socket.id, %{
          joined_at: :os.system_time(:seconds)
        })
    end

    visitor_id = session["guest_id"] || generate_visitor_id()
    state = VotingServer.get_state()

    socket =
      socket
      |> assign(:visitor_id, visitor_id)
      |> assign(:requested_category, category)
      |> assign(:page_title, "Vote - #{category}")
      |> assign(:online_count, 0)
      |> update_state(state)
      |> update_online_count()

    {:ok, socket}
  end

  @impl true
  def mount(_params, session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Spyfall.PubSub, "voting:updates")
      Phoenix.PubSub.subscribe(Spyfall.PubSub, "voting:presence")

      # Track this user's presence
      {:ok, _} =
        Presence.track(self(), "voting:presence", socket.id, %{
          joined_at: :os.system_time(:seconds)
        })
    end

    visitor_id = session["guest_id"] || generate_visitor_id()
    state = VotingServer.get_state()

    socket =
      socket
      |> assign(:visitor_id, visitor_id)
      |> assign(:requested_category, nil)
      |> assign(:page_title, "Voting")
      |> assign(:online_count, 0)
      |> update_state(state)
      |> update_online_count()

    {:ok, socket}
  end

  @impl true
  def handle_event("vote", %{"team" => team}, socket) do
    category = socket.assigns.current_category
    visitor_id = socket.assigns.visitor_id

    case VotingServer.cast_vote(visitor_id, team, category) do
      :ok ->
        state = VotingServer.get_state()
        {:noreply, update_state(socket, state)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_message(reason))}
    end
  end

  @impl true
  def handle_info(:state_updated, socket) do
    state = VotingServer.get_state()
    {:noreply, update_state(socket, state)}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{event: "presence_diff"}, socket) do
    {:noreply, update_online_count(socket)}
  end

  @impl true
  def handle_info({:EXIT, _pid, _reason}, socket) do
    # Handle process exits gracefully
    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket) do
    # Catch-all for any other messages
    {:noreply, socket}
  end

  @impl true
  def terminate(_reason, socket) do
    # Clean up presence tracking when LiveView terminates
    if connected?(socket) do
      Presence.untrack(self(), "voting:presence", socket.id)
    end

    :ok
  end

  defp update_state(socket, state) do
    has_voted =
      if state.current_category do
        VotingServer.has_visitor_voted?(socket.assigns.visitor_id, state.current_category)
      else
        false
      end

    # Check if voting has ever been started (has any votes or is currently active)
    has_started = state.voting_active or map_size(state.votes) > 0 or state.voting_complete

    socket
    |> assign(:current_category, state.current_category)
    |> assign(:current_category_index, state.current_category_index)
    |> assign(:voting_active, state.voting_active)
    |> assign(:votes, state.votes)
    |> assign(:all_teams, state.all_teams)
    |> assign(:all_categories, state.all_categories)
    |> assign(:voting_complete, state.voting_complete)
    |> assign(:has_voted, has_voted)
    |> assign(:winners, Map.get(state, :winners, %{}))
    |> assign(:has_started, has_started)
  end

  defp update_online_count(socket) do
    online_count =
      Presence.list("voting:presence")
      |> map_size()

    assign(socket, :online_count, online_count)
  end

  defp generate_visitor_id do
    :crypto.strong_rand_bytes(16) |> Base.encode64()
  end

  defp error_message(:voting_not_active), do: "Voting is not currently active"
  defp error_message(:wrong_category), do: "Invalid voting category"
  defp error_message(:invalid_team), do: "Invalid team selection"
  defp error_message(:already_voted), do: "You have already voted for this category"
  defp error_message(_), do: "An error occurred"

  defp get_vote_percentage(votes, category, team) do
    category_votes = Map.get(votes, category, %{})
    team_votes = Map.get(category_votes, team, 0)
    total_votes = category_votes |> Map.values() |> Enum.sum()

    if total_votes > 0 do
      round(team_votes / total_votes * 100)
    else
      0
    end
  end

  defp get_vote_count(votes, category, team) do
    category_votes = Map.get(votes, category, %{})
    Map.get(category_votes, team, 0)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto px-4 py-8 relative">
      <div class="absolute -top-2 -left-2 bg-indigo-600 text-white px-3 py-1 rounded-br-lg shadow-md z-10">
        <span class="text-sm font-medium">
          <span class="inline-block w-2 h-2 bg-green-400 rounded-full mr-1 animate-pulse"></span>
          {@online_count} voters online
        </span>
      </div>
      <%= if @voting_complete do %>
        <div class="text-center pt-4">
          <h1 class="text-3xl font-bold mb-8">Voting Complete!</h1>
          <div class="bg-white rounded-lg shadow-lg p-8">
            <h2 class="text-2xl font-semibold mb-6">Winners</h2>
            <div class="space-y-4">
              <%= for category <- @all_categories do %>
                <div class="border-b pb-4 last:border-b-0">
                  <h3 class="text-lg font-medium text-gray-700">{category}</h3>
                  <% category_winners = Map.get(@winners, category, []) %>
                  <%= if length(category_winners) == 0 do %>
                    <p class="text-xl font-semibold text-gray-500">No winner</p>
                  <% else %>
                    <%= if length(category_winners) == 1 do %>
                      <p class="text-xl font-semibold text-indigo-600">
                        🏆 {hd(category_winners)}
                      </p>
                    <% else %>
                      <p class="text-lg font-medium text-gray-600 mb-1">Tied Winners:</p>
                      <div class="space-y-1">
                        <%= for winner <- category_winners do %>
                          <p class="text-xl font-semibold text-indigo-600">🏆 {winner}</p>
                        <% end %>
                      </div>
                    <% end %>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      <% else %>
        <%= if @current_category != nil and @has_started do %>
          <div class="mb-8">
            <h1 class="text-3xl font-bold text-center mb-2">Vote for {@current_category}</h1>
            <p class="text-center text-gray-600">
              Category {@current_category_index + 1} of {length(@all_categories)}
            </p>
          </div>

          <%= if @has_voted do %>
            <div class="bg-green-50 border border-green-200 rounded-lg p-6 mb-6">
              <h2 class="text-xl font-semibold text-green-800 mb-2">Thank you for voting!</h2>
              <p class="text-green-700">Live results for {@current_category}:</p>
            </div>

            <div class="bg-white rounded-lg shadow-lg p-6">
              <h3 class="text-lg font-semibold mb-4">Current Results</h3>
              <div class="space-y-4">
                <%= for team <- @all_teams do %>
                  <div>
                    <div class="flex justify-between items-center mb-1">
                      <span class="text-sm font-medium">{team}</span>
                      <span class="text-sm text-gray-600">
                        {get_vote_count(@votes, @current_category, team)} votes
                        ({get_vote_percentage(@votes, @current_category, team)}%)
                      </span>
                    </div>
                    <div class="w-full bg-gray-200 rounded-full h-6 relative overflow-hidden">
                      <div
                        class="bg-indigo-600 h-6 rounded-full transition-all duration-500 ease-out flex items-center justify-end pr-2"
                        style={"width: #{get_vote_percentage(@votes, @current_category, team)}%"}
                      >
                        <% vote_percentage = get_vote_percentage(@votes, @current_category, team) %>
                        <%= if vote_percentage > 10 do %>
                          <span class="text-xs text-white font-semibold">
                            {vote_percentage}%
                          </span>
                        <% end %>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% else %>
            <div class="bg-white rounded-lg shadow-lg p-6">
              <h2 class="text-xl font-semibold mb-6">Select a team:</h2>
              <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                <%= for team <- @all_teams do %>
                  <button
                    phx-click="vote"
                    phx-value-team={team}
                    class="p-4 border-2 border-gray-200 rounded-lg hover:border-indigo-500 hover:bg-indigo-50 transition-colors duration-200 text-left"
                  >
                    <span class="text-lg font-medium">{team}</span>
                  </button>
                <% end %>
              </div>
            </div>
          <% end %>
        <% else %>
          <div class="text-center">
            <h1 class="text-3xl font-bold mb-4">No Active Voting</h1>
            <p class="text-gray-600">Please wait for the administrator to start a voting session.</p>
          </div>
        <% end %>
      <% end %>
    </div>
    """
  end
end
