@isTest
public class ServiceResourceWrapperTest {
    
    @isTest
    static void testDefaultConstructor() {
        // Arrange
        ServiceResourceWrapper wrapper;
        
        // Act
        wrapper = new ServiceResourceWrapper();
        
        // Assert
        System.assertEquals(null, wrapper.serviceResourceId, 'ServiceResourceId should be null');
        System.assertEquals('', wrapper.serviceResourceName, 'ServiceResourceName should be empty string');
        System.assertEquals('', wrapper.complianceMessages, 'ComplianceMessages should be empty string');
    }
    
    @isTest
    static void testParameterizedConstructor() {
        // Arrange
        Id testId = 'a0A000000000000AAA';
        String testName = 'Test Resource';
        String testMessages = 'Compliance message test';
        
        // Act
        ServiceResourceWrapper wrapper = new ServiceResourceWrapper(testId, testName, testMessages);
        
        // Assert
        System.assertEquals(testId, wrapper.serviceResourceId, 'ServiceResourceId should match input');
        System.assertEquals(testName, wrapper.serviceResourceName, 'ServiceResourceName should match input');
        System.assertEquals(testMessages, wrapper.complianceMessages, 'ComplianceMessages should match input');
    }
    
    @isTest
    static void testSettersAndGetters() {
        // Arrange
        ServiceResourceWrapper wrapper = new ServiceResourceWrapper();
        Id testId = 'a0A000000000000AAA';
        String testName = 'Test Resource';
        String testMessages = 'Compliance message test';
        
        // Act
        wrapper.serviceResourceId = testId;
        wrapper.serviceResourceName = testName;
        wrapper.complianceMessages = testMessages;
        
        // Assert
        System.assertEquals(testId, wrapper.serviceResourceId, 'ServiceResourceId getter/setter failed');
        System.assertEquals(testName, wrapper.serviceResourceName, 'ServiceResourceName getter/setter failed');
        System.assertEquals(testMessages, wrapper.complianceMessages, 'ComplianceMessages getter/setter failed');
    }
}