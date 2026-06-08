module AppLayout
  class TopbarComponent < ViewComponent::Base
    def initialize(title:, crumb: nil, new_button_label: nil, new_button_path: nil)
      @title = title
      @crumb = crumb
      @new_button_label = new_button_label
      @new_button_path = new_button_path
    end
  end
end
