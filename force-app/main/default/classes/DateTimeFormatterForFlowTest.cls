@IsTest
private class DateTimeFormatterForFlowTest {

    @IsTest
    static void testFormatUserTime() {
        // Create test data
        DateTime startDateTime = DateTime.newInstance(2025, 5, 10, 14, 30, 0); // 2:30 PM
        DateTime endDateTime = DateTime.newInstance(2025, 5, 10, 18, 45, 0);   // 6:45 PM

        // Prepare input
        DateTimeFormatterForFlow.Input input = new DateTimeFormatterForFlow.Input();
        input.startDateTime = startDateTime;
        input.endDateTime = endDateTime;

        List<DateTimeFormatterForFlow.Input> inputs = new List<DateTimeFormatterForFlow.Input>{ input };

        // Call method
        List<DateTimeFormatterForFlow.Output> results = DateTimeFormatterForFlow.formatUserTime(inputs);

        // Assert results
        System.assertEquals(1, results.size(), 'Should return one result');
        DateTimeFormatterForFlow.Output result = results[0];

        System.debug('Start Time Formatted: ' + result.startTimeFormatted);
        System.debug('End Time Formatted: ' + result.endTimeFormatted);

        // These will vary by time zone, so instead of strict string match, just ensure they're not null
        System.assertNotEquals(null, result.startTimeFormatted, 'Start time should not be null');
        System.assertNotEquals(null, result.endTimeFormatted, 'End time should not be null');
        System.assert(result.startTimeFormatted.contains('AM') || result.startTimeFormatted.contains('PM'),
                      'Start time should be in 12-hour format');
        System.assert(result.endTimeFormatted.contains('AM') || result.endTimeFormatted.contains('PM'),
                      'End time should be in 12-hour format');
    }
}