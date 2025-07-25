public class MultiPicklistToCollection {
    @InvocableMethod(label='Convert Multi-Picklist to Collection' 
                    description='Converts a multi-picklist string to a collection of strings' 
                    category='Data Processing')
    public static List<Results> convertToCollection(List<Requests> requests) {
        List<Results> response = new List<Results>();
        
        for(Requests req : requests) {
            Results res = new Results();
            List<String> outputCollection = new List<String>();
            
            // Check if input is not null or empty
            if(String.isNotBlank(req.inputMultiPicklist)) {
                // Split the multi-picklist string by semicolon
                outputCollection = req.inputMultiPicklist.split(';');
                // Trim whitespace from each value
                for(Integer i = 0; i < outputCollection.size(); i++) {
                    outputCollection[i] = outputCollection[i].trim();
                }
            }
            
            res.outputCollection = outputCollection;
            response.add(res);
        }
        
        return response;
    }
    
    // Input class for Flow
    public class Requests {
        @InvocableVariable(label='Input Multi-Picklist' 
                          description='Multi-picklist field value as a semicolon-separated string' 
                          required=true)
        public String inputMultiPicklist;
    }
    
    // Output class for Flow
    public class Results {
        @InvocableVariable(label='Output Collection' 
                          description='Collection of individual picklist values')
        public List<String> outputCollection;
    }
}