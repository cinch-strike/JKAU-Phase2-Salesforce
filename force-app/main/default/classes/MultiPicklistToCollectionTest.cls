@isTest
private class MultiPicklistToCollectionTest {
    
    @isTest
    static void testValidMultiPicklist() {
        // Test data setup
        List<MultiPicklistToCollection.Requests> requests = new List<MultiPicklistToCollection.Requests>();
        MultiPicklistToCollection.Requests req = new MultiPicklistToCollection.Requests();
        req.inputMultiPicklist = 'Value1;Value2;Value3';
        requests.add(req);
        
        // Execute test
        Test.startTest();
        List<MultiPicklistToCollection.Results> results = MultiPicklistToCollection.convertToCollection(requests);
        Test.stopTest();
        
        // Verify results
        System.assertEquals(1, results.size(), 'Should return one result');
        System.assertEquals(3, results[0].outputCollection.size(), 'Should return three values');
        System.assertEquals('Value1', results[0].outputCollection[0], 'First value should match');
        System.assertEquals('Value2', results[0].outputCollection[1], 'Second value should match');
        System.assertEquals('Value3', results[0].outputCollection[2], 'Third value should match');
    }
    
    @isTest
    static void testEmptyMultiPicklist() {
        // Test data setup
        List<MultiPicklistToCollection.Requests> requests = new List<MultiPicklistToCollection.Requests>();
        MultiPicklistToCollection.Requests req = new MultiPicklistToCollection.Requests();
        req.inputMultiPicklist = '';
        requests.add(req);
        
        // Execute test
        Test.startTest();
        List<MultiPicklistToCollection.Results> results = MultiPicklistToCollection.convertToCollection(requests);
        Test.stopTest();
        
        // Verify results
        System.assertEquals(1, results.size(), 'Should return one result');
        System.assertEquals(0, results[0].outputCollection.size(), 'Should return empty collection');
    }
    
    @isTest
    static void testNullMultiPicklist() {
        // Test data setup
        List<MultiPicklistToCollection.Requests> requests = new List<MultiPicklistToCollection.Requests>();
        MultiPicklistToCollection.Requests req = new MultiPicklistToCollection.Requests();
        req.inputMultiPicklist = null;
        requests.add(req);
        
        // Execute test
        Test.startTest();
        List<MultiPicklistToCollection.Results> results = MultiPicklistToCollection.convertToCollection(requests);
        Test.stopTest();
        
        // Verify results
        System.assertEquals(1, results.size(), 'Should return one result');
        System.assertEquals(0, results[0].outputCollection.size(), 'Should return empty collection');
    }
    
    @isTest
    static void testSingleValueMultiPicklist() {
        // Test data setup
        List<MultiPicklistToCollection.Requests> requests = new List<MultiPicklistToCollection.Requests>();
        MultiPicklistToCollection.Requests req = new MultiPicklistToCollection.Requests();
        req.inputMultiPicklist = 'SingleValue';
        requests.add(req);
        
        // Execute test
        Test.startTest();
        List<MultiPicklistToCollection.Results> results = MultiPicklistToCollection.convertToCollection(requests);
        Test.stopTest();
        
        // Verify results
        System.assertEquals(1, results.size(), 'Should return one result');
        System.assertEquals(1, results[0].outputCollection.size(), 'Should return one value');
        System.assertEquals('SingleValue', results[0].outputCollection[0], 'Single value should match');
    }
}