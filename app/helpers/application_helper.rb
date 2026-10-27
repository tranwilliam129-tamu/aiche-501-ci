module ApplicationHelper
  def navigation_link(label, path, active: current_page?(path))
    link_to label, path, class: "nav-link", aria: { current: active ? "page" : nil }
  end
end
