defmodule ContractManagerWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use ContractManagerWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  attr :container_class, :string, default: "max-w-7xl"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <div class="min-h-screen bg-[radial-gradient(circle_at_top_left,_rgba(14,116,144,0.08),_transparent_32rem)]">
      <header class="sticky top-0 z-40 border-b border-slate-200/80 bg-white/90 backdrop-blur-xl">
        <div class="mx-auto flex h-16 max-w-7xl items-center justify-between px-4 sm:px-6 lg:px-8">
          <.link
            navigate={if(@current_scope, do: ~p"/contracts", else: ~p"/")}
            class="group flex items-center gap-3"
          >
            <span class="grid size-9 place-items-center rounded-xl bg-slate-950 text-white shadow-sm transition group-hover:-translate-y-0.5">
              <.icon name="hero-document-text" class="size-5" />
            </span>
            <span>
              <span class="block text-sm font-bold tracking-tight text-slate-950">
                Contract Manager
              </span>
              <span class="block text-[10px] font-semibold uppercase tracking-[0.18em] text-cyan-700">
                Histórico verificável
              </span>
            </span>
          </.link>

          <div :if={@current_scope && @current_scope.user} class="flex items-center gap-2 sm:gap-4">
            <nav class="hidden items-center gap-1 sm:flex" aria-label="Navegação principal">
              <.link
                navigate={~p"/contracts"}
                class="rounded-lg px-3 py-2 text-sm font-semibold text-slate-600 transition hover:bg-slate-100 hover:text-slate-950"
              >
                Contratos
              </.link>
            </nav>
            <div class="hidden text-right md:block">
              <p class="max-w-52 truncate text-xs font-semibold text-slate-800">
                {@current_scope.user.email}
              </p>
              <p class="text-[10px] font-semibold uppercase tracking-wider text-slate-400">
                {role_label(@current_scope.user.role)}
              </p>
            </div>
            <.link
              href={~p"/users/settings"}
              class="grid size-9 place-items-center rounded-lg border border-slate-200 text-slate-500 transition hover:border-slate-300 hover:bg-white hover:text-slate-950"
              aria-label="Configurações"
            >
              <.icon name="hero-cog-6-tooth" class="size-4" />
            </.link>
            <.link
              href={~p"/users/log-out"}
              method="delete"
              class="grid size-9 place-items-center rounded-lg border border-slate-200 text-slate-500 transition hover:border-rose-200 hover:bg-rose-50 hover:text-rose-700"
              aria-label="Sair"
            >
              <.icon name="hero-arrow-right-start-on-rectangle" class="size-4" />
            </.link>
          </div>
        </div>
      </header>

      <main class="px-4 py-8 sm:px-6 sm:py-12 lg:px-8">
        <div class={["mx-auto", @container_class]}>
          {render_slot(@inner_block)}
        </div>
      </main>
      <footer class="border-t border-slate-200/70 px-4 py-6 text-center text-xs text-slate-400">
        Snapshots imutáveis · SHA-256 · Histórico encadeado
      </footer>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  defp role_label(:admin), do: "Administrador"
  defp role_label(:editor), do: "Editor"
  defp role_label(:viewer), do: "Leitor"
  defp role_label(_), do: "Usuário"

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
