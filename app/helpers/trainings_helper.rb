# frozen_string_literal: true

# = TrainingsHelper
#
# Date labels for the "Creative trainings" gallery.
#
module TrainingsHelper
  # Returns the localized weekday name of the training date (e.g.: "Mercoledì").
  def training_weekday(training)
    l(training.training_date.to_date, format: '%A').upcase_first
  end

  # Returns the localized training date, without the weekday (e.g.: "30 dicembre 2026").
  def training_date_label(training)
    l(training.training_date.to_date, format: '%-d %B %Y')
  end

  # Returns the full title for the training (e.g.: "Mercoledì 30 dicembre 2026").
  def training_date_title(training)
    "#{training_weekday(training)} #{training_date_label(training)}"
  end

  # Returns the alternative text for the training picture.
  def training_picture_alt(training)
    "#{training_date_title(training)}, #{training.created_by}"
  end
end
