Rails.application.config.to_prepare do
  ActionView::Helpers::FormBuilder.include(ErrorMessagesHelper::FormBuilderAdditions)
end
