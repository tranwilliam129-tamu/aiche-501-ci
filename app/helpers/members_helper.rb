module MembersHelper
  def profile_select_options(names, current_value)
    # Keep the exact stored value (including legacy spelling/case) selectable.
    # Do not normalize classifications: existing reports may rely on those strings.
    choices = names.dup
    choices << current_value if current_value.present? && !choices.include?(current_value)
    options_for_select(choices, current_value)
  end
end
