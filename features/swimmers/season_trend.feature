# language:en

Feature: Swimmer Season trend page
  As a logged-in user
  I want to be able to compare the current season results of a swimmer
  Against the results of the previous 3 seasons, for each event type

  Scenario: accessing the season trend requires authentication
    Given I have an associated swimmer on a confirmed account
    And I have a chosen a random swimmer with results in the championship year 2017
    But I am not signed in
    When I browse to the radiography of the chosen swimmer
    And I click on '#swimmer-buttons #btn-season-trend'
    Then I get redirected to the sign-in page
    When I fill the log-in form as the confirmed user
    Then the user row is signed-in
    And a flash 'devise.sessions.signed_in' message is present
    And I am at the season trend page of the chosen swimmer
    And I can see the chosen swimmer's name as subtitle of the season trend page

  Scenario: logged-in user browsing the season trend of a past championship year
    Given I am already signed-in and at the root page
    And I have a chosen a random swimmer with results in the championship year 2017
    When I browse to the season trend page of the chosen swimmer for the base year 2017
    Then I am at the season trend page of the chosen swimmer
    And I can see the chosen swimmer's name as subtitle of the season trend page
    And the season trend base year label is '2017/18'
    And I see at least one season trend summary row
    When I expand the details of a random season trend row
    Then I see the season table with 4 season rows for the expanded season trend row
    And I see the season trend chart ready for the expanded season trend row

  Scenario: logged-in user selecting a different base year on the season trend page
    Given I am already signed-in and at the root page
    And I have a chosen a random swimmer with results in the championship year 2017
    When I browse to the season trend page of the chosen swimmer for the base year 2017
    Then the season trend base year label is '2017/18'
    When I fill the 'base_year' field with '2016'
    And I click on '#btn-select-base-year'
    Then I am at the season trend page of the chosen swimmer
    And the season trend base year label is '2016/17'
