defmodule ContractManagerWeb.Router do
  use ContractManagerWeb, :router

  import ContractManagerWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ContractManagerWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug :fetch_current_scope_for_user
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", ContractManagerWeb do
    pipe_through :browser

    get "/", PageController, :home
  end

  # Other scopes may use custom stacks.
  # scope "/api", ContractManagerWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:contract_manager, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: ContractManagerWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  ## Authentication routes

  scope "/", ContractManagerWeb do
    pipe_through [:browser, :require_authenticated_user]

    live_session :require_authenticated_user,
      on_mount: [{ContractManagerWeb.UserAuth, :require_authenticated}] do
      live "/users/settings", UserLive.Settings, :edit
      live "/users/settings/confirm-email/:token", UserLive.Settings, :confirm_email
      live "/contracts", ContractLive.Index, :index
      live "/contracts/new", ContractLive.Form, :new
      live "/contracts/:id", ContractLive.Show, :show
      live "/contracts/:id/edit", ContractLive.Form, :edit
      live "/contracts/:id/history", ContractLive.History, :history
      live "/contracts/:id/versions/:version_id", ContractLive.VersionShow, :show
      live "/contracts/:id/compare", ContractLive.Compare, :compare
    end

    get "/contracts/:contract_id/versions/:version_id/document", DocumentController, :show
    post "/contracts/:contract_id/pdf", PdfController, :create
    post "/users/update-password", UserSessionController, :update_password
  end

  scope "/", ContractManagerWeb do
    pipe_through [:browser]

    live_session :current_user,
      on_mount: [{ContractManagerWeb.UserAuth, :mount_current_scope}] do
      live "/users/register", UserLive.Registration, :new
      live "/users/log-in", UserLive.Login, :new
      live "/users/log-in/:token", UserLive.Confirmation, :new
    end

    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end
end
