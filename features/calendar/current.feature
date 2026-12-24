# language:en

Feature: Current season Calendar
  As a logged-in user
  I want to be able to see the current and still "open" meetings of the latest
  championship seasons on a monthly calendar
  And I want to be able to "star" them as interesting for me
  Also, if I have team management grants
  I want to be able to tag any of these meeting as interesting for one of my teams

  Scenario: calendar access requires authentication but not an associated swimmer
    Given no user session exists
    And there is a confirmed account available
    And there are at least 3 unexpired calendar rows in the current month
    And there are some expired calendar rows in the current month, if possible
    When I browse to '/calendars/current'
    Then I get redirected to '/users/sign_in'
    When I fill the log-in form with the available credentials
    Then I am at the Calendars 'current' page
    And I see the month view of the current month
    And I can see the calendar row star button enabled or disabled depending on the row status

  Scenario: the meetings of the month are shown on the grid and in the list below it
    Given I am already signed-in and at the root page
    And there are at least 3 unexpired calendar rows in the current month
    When I browse to '/calendars/current'
    Then I see the month view of the current month
    And each meeting of the current month is shown both as a chip and as a card

  Scenario: tapping a day filters the list of meetings
    Given I am already signed-in and at the root page
    And there are at least 3 unexpired calendar rows in the current month
    And there are some expired calendar rows in the current month, if possible
    When I browse to '/calendars/current'
    And I tap on a day of the month having some meetings
    Then only the meetings of that day are listed
    When I tap again on the same day
    Then the meetings of the whole month are listed
    When I tap on a day of the month having some meetings
    Then only the meetings of that day are listed
    When I tap on the button to show the whole month
    Then the meetings of the whole month are listed
    When I tap on a day of the month without meetings
    Then I see that there are no meetings on that day

  Scenario: tapping a meeting chip shows its day and, except on touch screens, expands its card
    Given I am already signed-in and at the root page
    And there are at least 3 unexpired calendar rows in the current month
    When I browse to '/calendars/current'
    And I tap on the chip of one of the meetings of the month
    Then only the meetings of that day are listed
    And the card of the tapped meeting is expanded, unless on a touch screen

  Scenario: tapping a meeting name shows its sessions and events
    Given I am already signed-in and at the root page
    And there are at least 3 unexpired calendar rows in the current month
    And one of the unexpired meetings of the current month has sessions and events
    When I browse to '/calendars/current'
    And I tap on the name of the meeting with sessions and events
    Then I see the sessions and events of that meeting with the link to its page
    When I tap again on the name of that meeting
    Then the card of that meeting is collapsed

  Scenario: logged-in user without associated swimmer, starring/unstarring a meeting for himself
    Given I am already signed-in and at the root page
    And there are at least 3 unexpired calendar rows in the current month
    When I browse to '/calendars/current'
    Then I am at the Calendars 'current' page
    When I choose a row from the displayed calendar page to be starred for myself
    Then the chips of the chosen meeting hide the star mark
    When I click to tag for myself the chosen calendar row
    Then I can see the chosen calendar row has been starred
    And the chips of the chosen meeting show the star mark
    When I click to tag for myself the chosen calendar row
    Then I can see the chosen calendar row has been unstarred
    And the chips of the chosen meeting hide the star mark

  Scenario: logged-in user with Team Management grants, tagging/untagging a meeting for a team
    Given I have an associated swimmer on a team manager account and have already signed-in
    And there are at least 3 unexpired calendar rows in the current month
    And there are some expired calendar rows in the current month, if possible
    When I browse to '/calendars/current'
    Then I am at the Calendars 'current' page
    And I can see the calendar row star button enabled or disabled depending on the row status
    And I can see the calendar team star button enabled or disabled depending on the row status
    When I choose a row from the displayed calendar page for team tagging
    And I click to tag the chosen calendar row for one of my teams
    Then the team star modal appears
    When I select the first team on the list to be tagged for the calendar
    And I click the team selection modal to confirm the default selection
    Then I can see the chosen calendar row has been tagged for the team
    When I click to tag the chosen calendar row for one of my teams
    And the team star modal appears
    And I click the team selection modal to confirm the default selection
    Then I can see the chosen calendar row has been untagged for the team

  Scenario: users without managed teams cannot tag meetings for a team
    Given I am already signed-in and at the root page
    And there are at least 3 unexpired calendar rows in the current month
    When I browse to '/calendars/current'
    Then there are no team star buttons on the meeting cards

  Scenario: moving through the months
    Given I am already signed-in and at the root page
    And there are at least 1 unexpired calendar rows in the current month
    And there is a calendar row in the previous month
    And there is a calendar row in the next month
    When I browse to '/calendars/current'
    And I click on the 'next' month link
    Then I see the next month in the month view
    When I click on the 'today' month link
    Then I see the current month in the month view
    When I click on the 'previous' month link
    Then I see the previous month in the month view

  Scenario: the month links are disabled at the ends of the calendar range
    Given I am already signed-in and at the root page
    And there is a calendar row in the previous month
    And there is a calendar row in the next month
    When I browse to the last month of the calendar range
    Then the 'next' month link is disabled
    When I browse to the first month of the calendar range
    Then the 'previous' month link is disabled

  Scenario: searching a meeting by name shows the list of the results
    Given I am already signed-in and at the root page
    And there are at least 3 unexpired calendar rows in the current month
    When I browse to '/calendars/current'
    And I search the calendar for the name of one of the meetings of the month
    Then I see the search results list including that meeting
    When I click on the link to go back to the month view
    Then I am at the Calendars 'current' page
    And I see the month view of the current month
