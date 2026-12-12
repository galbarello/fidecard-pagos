module ErrorMessagesHelper
  # Render validation error messages for the given objects.
  def error_messages_for(*objects)
    options = objects.extract_options!
    options[:header_message] ||= I18n.t(:"activerecord.errors.header", default: "Campos inválidos")
    options[:message] ||= I18n.t(:"activerecord.errors.message", default: "Corrija los siguientes errores e intente nuevamente:")
    messages = objects.compact.map { |o| o.errors.full_messages }.flatten
    unless messages.empty?
      content_tag(:div, role: "alert", class: "mb-4 rounded-xl border border-rose-200 bg-rose-50 p-4 text-sm text-rose-900") do
        list_items = messages.map { |msg| content_tag(:li, msg) }
        content_tag(:h2, options[:header_message], class: "font-semibold text-rose-800") +
          content_tag(:p, options[:message], class: "mt-1 text-rose-700") +
          content_tag(:ul, safe_join(list_items), class: "mt-2 list-disc space-y-1 pl-5 text-rose-800")
      end
    end
  end

  module FormBuilderAdditions
    def error_messages(options = {})
      @template.error_messages_for(@object, options)
    end
  end
end
