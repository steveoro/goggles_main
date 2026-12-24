# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Calendar::StarMarkComponent, type: :component do
  context 'when starred,' do
    subject { render_inline(described_class.new(starred: true)) }

    it 'renders the star icon with an accessible label' do
      expect(subject.at_css('i.fa.fa-star')).to be_present
      expect(subject.at_css('i.fa.fa-star')['aria-label']).to eq(I18n.t('calendars.dashboard.starred_title'))
    end
  end

  [false, nil].each do |value|
    context "when the parameter is #{value.inspect}," do
      subject { render_inline(described_class.new(starred: value)).to_html }

      it_behaves_like('any subject that renders nothing')
    end
  end
end
