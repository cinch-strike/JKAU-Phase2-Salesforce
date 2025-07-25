public class DateTimeFormatterForFlow {
    
    public class Input {
        @InvocableVariable(label='Start DateTime' required=true)
        public DateTime startDateTime;

        @InvocableVariable(label='End DateTime' required=true)
        public DateTime endDateTime;
    }

    public class Output {
        @InvocableVariable(label='Start Time Formatted')
        public String startTimeFormatted;

        @InvocableVariable(label='End Time Formatted')
        public String endTimeFormatted;
    }

    @InvocableMethod(label='Format DateTime to User Time (12-Hour Format)' description='Returns formatted 12-hour time strings in user’s timezone for 2 DateTimes')
    public static List<Output> formatUserTime(List<Input> requests) {
        List<Output> results = new List<Output>();

        for (Input req : requests) {
            Output o = new Output();
            
            // Convert DateTimes to the running user's time zone
            o.startTimeFormatted = req.startDateTime.format('h:mm a');
            o.endTimeFormatted = req.endDateTime.format('h:mm a');

            results.add(o);
        }

        return results;
    }
}