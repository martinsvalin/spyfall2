defmodule SpyfallWeb.VotingAdminLive do
  use SpyfallWeb, :live_view
  alias Spyfall.Voting.Server, as: VotingServer
  alias SpyfallWeb.Presence

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Spyfall.PubSub, "voting:updates")
      # Subscribe to presence updates to see visitor count, but don't track admin
      Phoenix.PubSub.subscribe(Spyfall.PubSub, "voting:presence")
    end

    state = VotingServer.get_state()

    socket =
      socket
      |> assign(:page_title, "Voting Admin")
      |> assign(:online_count, 0)
      |> update_state(state)
      |> update_online_count()

    # Wide layout: the default :app layout caps content at max-w-2xl, which is far
    # too narrow for a 27-team results grid.
    {:ok, socket, layout: {SpyfallWeb.Layouts, :admin}}
  end

  @impl true
  def handle_event("start_voting", _params, socket) do
    case VotingServer.start_voting() do
      :ok ->
        state = VotingServer.get_state()
        {:noreply, update_state(socket, state) |> put_flash(:info, "Voting started!")}

      {:error, :voting_complete} ->
        {:noreply, put_flash(socket, :error, "Voting has already been completed")}
    end
  end

  @impl true
  def handle_event("stop_voting", _params, socket) do
    VotingServer.stop_voting()
    state = VotingServer.get_state()
    {:noreply, update_state(socket, state) |> put_flash(:info, "Voting stopped!")}
  end

  @impl true
  def handle_event("next_category", _params, socket) do
    VotingServer.next_category()
    state = VotingServer.get_state()

    socket =
      if state.voting_complete do
        put_flash(socket, :info, "All categories complete! Showing final results.")
      else
        put_flash(socket, :info, "Moved to next category!")
      end

    {:noreply, update_state(socket, state)}
  end

  @impl true
  def handle_event("reset_voting", _params, socket) do
    VotingServer.reset_voting()
    state = VotingServer.get_state()
    {:noreply, update_state(socket, state) |> put_flash(:info, "Voting has been reset!")}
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

  defp update_state(socket, state) do
    socket
    |> assign(:current_category, state.current_category)
    |> assign(:current_category_index, state.current_category_index)
    |> assign(:voting_active, state.voting_active)
    |> assign(:votes, state.votes)
    |> assign(:all_teams, state.all_teams)
    |> assign(:all_categories, state.all_categories)
    |> assign(:voting_complete, state.voting_complete)
    |> assign(:winners, Map.get(state, :winners, %{}))
  end

  defp update_online_count(socket) do
    online_count =
      Presence.list("voting:presence")
      |> map_size()

    assign(socket, :online_count, online_count)
  end

  defp get_total_votes(votes, category) do
    category_votes = Map.get(votes, category, %{})
    category_votes |> Map.values() |> Enum.sum()
  end

  # Returns {team, count, percentage} for every team, highest first, ties by name.
  # Computed once per render so the results grid doesn't recount votes per team.
  defp sorted_results(votes, category, teams) do
    category_votes = Map.get(votes, category, %{})
    total_votes = category_votes |> Map.values() |> Enum.sum()

    teams
    |> Enum.map(fn team ->
      count = Map.get(category_votes, team, 0)
      percentage = if total_votes > 0, do: round(count / total_votes * 100), else: 0
      {team, count, percentage}
    end)
    |> Enum.sort_by(fn {team, count, _percentage} -> {-count, team} end)
  end

  defp get_leading_teams(votes, category) do
    category_votes = Map.get(votes, category, %{})

    if map_size(category_votes) > 0 do
      max_votes = category_votes |> Map.values() |> Enum.max()

      category_votes
      |> Enum.filter(fn {_team, count} -> count == max_votes end)
      |> Enum.map(fn {team, _count} -> team end)
      |> Enum.sort()
    else
      []
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="relative">
      <div class="absolute -top-2 -left-2 bg-red-600 text-white px-3 py-1 rounded-br-lg shadow-md z-10">
        <span class="text-sm font-medium">
          <span class="inline-block w-2 h-2 bg-green-400 rounded-full mr-1 animate-pulse"></span>
          {@online_count} visitors online
        </span>
      </div>
      <div class="mb-4 pt-6">
        <h1 class="text-2xl font-bold mb-3">Voting Admin Dashboard</h1>
        
    <!-- Control Panel -->
        <div class="bg-white rounded-lg shadow-lg p-4 mb-4">
          <h2 class="text-lg font-semibold mb-3">Controls</h2>

          <%= if @voting_complete do %>
            <div class="space-y-4">
              <p class="text-lg text-green-600 font-medium">✓ All voting complete!</p>
              <button
                phx-click="reset_voting"
                class="px-6 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
              >
                Reset All Voting
              </button>
            </div>
          <% else %>
            <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
              <%= if @voting_active do %>
                <button
                  phx-click="stop_voting"
                  class="px-6 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                >
                  Stop Voting
                </button>
              <% else %>
                <button
                  phx-click="start_voting"
                  class="px-6 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
                >
                  Start Voting
                </button>
              <% end %>

              <button
                phx-click="next_category"
                class="px-6 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
              >
                Next Category →
              </button>

              <button
                phx-click="reset_voting"
                class="px-6 py-2 bg-gray-600 text-white rounded-lg hover:bg-gray-700 transition-colors"
              >
                Reset All
              </button>

              <div class="flex items-center">
                <span class={"px-3 py-1 rounded-full text-sm font-medium #{if @voting_active, do: "bg-green-100 text-green-800", else: "bg-gray-100 text-gray-800"}"}>
                  Status: {(@voting_active && "Active") || "Inactive"}
                </span>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Current Status -->
        <%= if not @voting_complete do %>
          <div class="bg-white rounded-lg shadow-lg px-4 py-3 mb-4 flex flex-wrap items-baseline gap-x-6 gap-y-1">
            <span class="text-sm text-gray-600">
              Current Category
              <span class="text-base font-medium text-gray-900 ml-1">
                {@current_category || "None"}
              </span>
            </span>
            <span class="text-sm text-gray-600">
              Progress
              <span class="text-base font-medium text-gray-900 ml-1">
                {@current_category_index + 1} / {length(@all_categories)}
              </span>
            </span>
            <span class="text-sm text-gray-600">
              Total Votes
              <span class="text-base font-medium text-gray-900 ml-1">
                {get_total_votes(@votes, @current_category)}
              </span>
            </span>
          </div>
          
    <!-- Live Results -->
          <%= if @current_category do %>
            <div class="bg-white rounded-lg shadow-lg p-4 mb-4">
              <% leading = get_leading_teams(@votes, @current_category) %>
              <% has_votes = get_total_votes(@votes, @current_category) > 0 %>
              <h2 class="text-lg font-semibold mb-3">
                Live Results: {@current_category}
                <%= if has_votes do %>
                  <span class="text-sm font-normal text-gray-600 ml-2">
                    <%= if length(leading) == 1 do %>
                      (Leading: {hd(leading)})
                    <% else %>
                      (Tied: {Enum.join(leading, ", ")})
                    <% end %>
                  </span>
                <% end %>
              </h2>

              <div class="columns-1 sm:columns-2 xl:columns-3 gap-3">
                <%= for {team, count, percentage} <- sorted_results(@votes, @current_category, @all_teams) do %>
                  <% is_leading = count > 0 and team in leading %>
                  <div class="break-inside-avoid mb-1.5" data-team={team} data-votes={count}>
                    <div class={"relative flex items-center h-7 rounded overflow-hidden #{if is_leading, do: "bg-green-50 ring-1 ring-green-400", else: "bg-gray-100"}"}>
                      <div
                        class={"absolute inset-y-0 left-0 transition-all duration-500 ease-out #{if is_leading, do: "bg-green-300", else: "bg-indigo-200"}"}
                        style={"width: #{percentage}%"}
                      >
                      </div>
                      <div class="relative flex items-center justify-between w-full gap-2 px-2">
                        <span
                          class={"flex-1 min-w-0 truncate text-xs #{if is_leading, do: "font-semibold text-green-900", else: "font-medium text-gray-900"}"}
                          title={team}
                        >
                          {team}
                        </span>
                        <span class="text-xs text-gray-700 tabular-nums whitespace-nowrap">
                          {count} · {percentage}%
                        </span>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Category Progress -->
          <div class="bg-white rounded-lg shadow-lg p-4">
            <h2 class="text-lg font-semibold mb-3">Category Progress</h2>
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2">
              <%= for {category, index} <- Enum.with_index(@all_categories) do %>
                <div class={"flex items-center justify-between px-3 py-2 rounded-lg #{if index == @current_category_index, do: "bg-indigo-100 border-2 border-indigo-500", else: (if index < @current_category_index, do: "bg-green-50 border border-green-300", else: "bg-gray-50 border border-gray-200")}"}>
                  <div class="flex items-center">
                    <span class={"mr-3 #{if index < @current_category_index, do: "text-green-600", else: (if index == @current_category_index, do: "text-indigo-600", else: "text-gray-400")}"}>
                      <%= if index < @current_category_index do %>
                        ✓
                      <% else %>
                        {index + 1}
                      <% end %>
                    </span>
                    <span class={"font-medium #{if index == @current_category_index, do: "text-indigo-900", else: ""}"}>
                      {category}
                    </span>
                  </div>
                  <div class="text-sm text-gray-600">
                    <%= if index < @current_category_index or (index == @current_category_index and Map.has_key?(@votes, category)) do %>
                      {get_total_votes(@votes, category)} votes
                    <% else %>
                      Pending
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% else %>
          <!-- Final Results Summary -->
          <div class="bg-white rounded-lg shadow-lg p-8">
            <h2 class="text-2xl font-semibold mb-6 text-center">🏆 Final Results 🏆</h2>

            <div class="space-y-6">
              <%= for category <- @all_categories do %>
                <div class="border-b pb-6 last:border-b-0">
                  <h3 class="text-lg font-medium text-gray-700 mb-3">{category}</h3>

                  <div class="mb-3">
                    <div class="flex flex-wrap items-center justify-between gap-2">
                      <% category_winners = Map.get(@winners, category, []) %>
                      <%= if length(category_winners) == 0 do %>
                        <div class="flex items-center">
                          <span class="text-xl font-bold text-gray-500">No winner</span>
                        </div>
                      <% else %>
                        <%= if length(category_winners) == 1 do %>
                          <div class="flex items-center">
                            <span class="text-2xl mr-2">🥇</span>
                            <span class="text-xl font-bold text-indigo-600">
                              {hd(category_winners)}
                            </span>
                          </div>
                        <% else %>
                          <div>
                            <span class="text-lg font-medium text-gray-600">Tied Winners:</span>
                            <div class="flex flex-wrap gap-2 mt-1">
                              <%= for winner <- category_winners do %>
                                <span class="text-xl font-bold text-indigo-600">
                                  🥇 {winner}
                                </span>
                              <% end %>
                            </div>
                          </div>
                        <% end %>
                      <% end %>
                      <span class="text-sm text-gray-600">
                        Total votes: {get_total_votes(@votes, category)}
                      </span>
                    </div>
                  </div>
                  
    <!-- Show vote breakdown -->
                  <% category_winners = Map.get(@winners, category, []) %>
                  <div class="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 xl:grid-cols-5 gap-1 mt-3">
                    <%= for {team, count, _percentage} <- sorted_results(@votes, category, @all_teams) do %>
                      <div
                        class={"flex min-w-0 items-center justify-between gap-1 text-xs px-2 py-1 rounded #{if team in category_winners, do: "bg-indigo-100 font-semibold", else: "bg-gray-50"}"}
                        title={team}
                        data-team={team}
                        data-votes={count}
                      >
                        <span class="flex-1 min-w-0 truncate">{team}</span>
                        <span class="tabular-nums">{count}</span>
                      </div>
                    <% end %>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end
