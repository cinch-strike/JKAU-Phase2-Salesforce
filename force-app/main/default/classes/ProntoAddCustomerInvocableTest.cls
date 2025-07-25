@IsTest
private class ProntoAddCustomerInvocableTest {
    
    // Mock Implementation
    private class ProntoHttpMock implements HttpCalloutMock {
        
        // We'll store two scenario strings:
        // 1) loginScenario
        // 2) custPostScenario
        private String loginScenario;
        private String custPostScenario;
        
        // Constructor
        public ProntoHttpMock(String loginScenario, String custPostScenario) {
            this.loginScenario = loginScenario;
            this.custPostScenario = custPostScenario;
        }
        
        // respond(...) method must return an HTTPResponse
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/xml');
            res.setStatusCode(200);
            
            if (req.getEndpoint().contains('/login')) {
                // Return one of the possible login XMLs
                if (loginScenario == 'loginSuccess') {
                    // statusId=200, valid token
                    res.setBody(
    '<?xml version="1.0" encoding="UTF-8"?>' +
    '<AuthInfo>' +
    '    <token>abc123</token>' +
    '    <AuthStatus>' +
    '        <Id>200</Id>' +
    '        <Description>LOGIN_OK</Description>' +
    '    </AuthStatus>' +
    '</AuthInfo>'
                    );
                } else if (loginScenario == 'loginFail') {
                    // statusId=401, invalid login
                    res.setBody(
    '<?xml version="1.0" encoding="UTF-8"?>' +
    '<AuthInfo>' +
    '    <token/>' +
    '    <AuthStatus>' +
    '        <Id>401</Id>' +
    '        <Description>INVALID_USERNAME_OR_PASSWORD</Description>' +
    '    </AuthStatus>' +
    '</AuthInfo>'
                    );
                } else if (loginScenario == 'throwException') {
                    // We'll simulate we can't even parse the response (like a 500).
                    // We can set a non-XML body or something that leads to an exception.
                    res.setBody('NOT_XML_AT_ALL');
                }
                
            } else if (req.getEndpoint().contains('/api/cuspostnewcustomer')) {
                
                // Return based on custPostScenario
                if (custPostScenario == 'okNoErrors') {
                    // Sample success from your scenario
                    res.setBody(
    '<CusPostNewCustomerResponse>' +
    '    <APIResponseStatus>' +
    '        <Code>OK</Code>' +
    '    </APIResponseStatus>' +
    '    <Customers>' +
    '        <Customer>' +
    '            <CustomerCode>D0125553</CustomerCode>' +
    '            <Result>Customer D0125553 Added</Result>' +
    '        </Customer>' +
    '    </Customers>' +
    '</CusPostNewCustomerResponse>'
                    );
                } else if (custPostScenario == 'codeNotOK') {
                    // Code != OK
                    res.setBody(
    '<CusPostNewCustomerResponse>' +
    '    <APIResponseStatus>' +
    '        <Code>FAILED</Code>' +
    '    </APIResponseStatus>' +
    '    <Customers/>' +
    '</CusPostNewCustomerResponse>'
                    );
                } else if (custPostScenario == 'okWithErrors') {
                    // Code=OK but has <APIErrors>
                    res.setBody(
    '<?xml version="1.0" encoding="UTF-8"?>' +
    '<CusPostNewCustomerResponse xmlns="http://www.pronto.net/cus/1.0.0">' +
    '    <APIResponseStatus>' +
    '        <Code>OK</Code>' +
    '        <APIErrors>' +
    '            <APIError>' +
    '                <Desc>Cannot determine Territory</Desc>' +
    '                <Code>Cannot determine Territory</Code>' +
    '                <Value></Value>' +
    '            </APIError>' +
    '        </APIErrors>' +
    '    </APIResponseStatus>' +
    '    <Customers/>' +
    '</CusPostNewCustomerResponse>'
                    );
                }
            }
            
            return res;
        }
    }
    
    // 1) Test - Successful login + successful second call
    @IsTest
    static void testSuccessLogin_SuccessCustPost() {
        // Mock: login success, second call success
        Test.setMock(
            HttpCalloutMock.class,
            new ProntoHttpMock('loginSuccess', 'okNoErrors')
        );

        // Prepare input for the invocable
        ProntoAddCustomerInvocable.InvocableInput input = new ProntoAddCustomerInvocable.InvocableInput();
        input.requestXml = '<SomeRequest>Example</SomeRequest>';

        // Call the invocable
        List<ProntoAddCustomerInvocable.InvocableOutput> outputs =
            ProntoAddCustomerInvocable.postNewCustomer(new List<ProntoAddCustomerInvocable.InvocableInput> { input });
        
        // Assertions
        System.assertEquals(1, outputs.size(), 'Expected 1 output record');
        ProntoAddCustomerInvocable.InvocableOutput out = outputs[0];
        
        System.assertEquals(true, out.isSuccessful, 'Should be successful');
        System.assertEquals('D0125553', out.customerCode, 'Should parse the correct customer code');
        System.assertEquals(null, out.errorCode, 'No error code expected');
        System.assertEquals(null, out.errorDesc, 'No error desc expected');
    }
    
    // 2) Test - Successful login + second call returns <Code> != OK
    @IsTest
    static void testSuccessLogin_CodeNotOK() {
        Test.setMock(
            HttpCalloutMock.class,
            new ProntoHttpMock('loginSuccess', 'codeNotOK')
        );
        
        ProntoAddCustomerInvocable.InvocableInput input = new ProntoAddCustomerInvocable.InvocableInput();
        input.requestXml = '<SomeRequest>Example</SomeRequest>';
        
        List<ProntoAddCustomerInvocable.InvocableOutput> outputs =
            ProntoAddCustomerInvocable.postNewCustomer(new List<ProntoAddCustomerInvocable.InvocableInput> { input });
        
        // Assertions
        System.assertEquals(1, outputs.size(), 'Expected 1 output record');
        ProntoAddCustomerInvocable.InvocableOutput out = outputs[0];
        
        System.assertEquals(false, out.isSuccessful, 'Should be unsuccessful');
        System.assertEquals(null, out.customerCode, 'No customer code expected');
        System.assertEquals('APIResponseStatus.Code', out.errorCode, 'Matches the code used in Apex for non-OK scenario');
        System.assertEquals(true, out.errorDesc.contains('Response code was: FAILED'), 'Should contain the failed code');
    }

    // 3) Test - Successful login + second call returns code=OK but <APIErrors> present
    @IsTest
    static void testSuccessLogin_OkWithAPIErrors() {
        Test.setMock(
            HttpCalloutMock.class,
            new ProntoHttpMock('loginSuccess', 'okWithErrors')
        );
        
        ProntoAddCustomerInvocable.InvocableInput input = new ProntoAddCustomerInvocable.InvocableInput();
        input.requestXml = '<SomeRequest>Example</SomeRequest>';
        
        List<ProntoAddCustomerInvocable.InvocableOutput> outputs =
            ProntoAddCustomerInvocable.postNewCustomer(new List<ProntoAddCustomerInvocable.InvocableInput> { input });
        
        // Assertions
        System.assertEquals(1, outputs.size(), 'Expected 1 output record');
        ProntoAddCustomerInvocable.InvocableOutput out = outputs[0];
        
        System.assertEquals(false, out.isSuccessful, 'Should be unsuccessful');
        System.assertEquals(null, out.customerCode, 'No customer code expected');
        System.assertEquals('Cannot determine Territory', out.errorCode, 'Error code from the <APIError>/<Code>');
        System.assertEquals('Cannot determine Territory', out.errorDesc, 'Error desc from the <APIError>/<Desc>');
    }
    
    // 4) Test - Login fails
    @IsTest
    static void testLoginFail() {
        Test.setMock(
            HttpCalloutMock.class,
            new ProntoHttpMock('loginFail', 'okNoErrors')
        );
        
        ProntoAddCustomerInvocable.InvocableInput input = new ProntoAddCustomerInvocable.InvocableInput();
        input.requestXml = '<SomeRequest>Example</SomeRequest>';
        
        List<ProntoAddCustomerInvocable.InvocableOutput> outputs =
            ProntoAddCustomerInvocable.postNewCustomer(new List<ProntoAddCustomerInvocable.InvocableInput> { input });
        
        // Assertions
        System.assertEquals(1, outputs.size(), 'Expected 1 output record');
        ProntoAddCustomerInvocable.InvocableOutput out = outputs[0];
        
        System.assertEquals(false, out.isSuccessful, 'Should be unsuccessful because login failed');
        System.assertEquals(null, out.customerCode, 'No customer code on login fail');
        System.assertEquals('401', out.errorCode, 'Comes from <Id>401</Id>');
        System.assertEquals('INVALID_USERNAME_OR_PASSWORD', out.errorDesc, 'Matches <Description>');
    }
    
    // 5) (Optional) Test - We throw an exception (e.g. invalid XML in second call)
    @IsTest
    static void testExceptionThrownOnSecondCall() {
        // We'll simulate login success but then for second call we do something that can cause parse error
        // E.g. pass scenario 'throwException' or just an empty scenario. 
        // Here let's re-use 'throwException' for the second call to produce invalid XML.
        Test.setMock(
            HttpCalloutMock.class,
            new ProntoHttpMock('loginSuccess', 'throwException')
        );
        
        ProntoAddCustomerInvocable.InvocableInput input = new ProntoAddCustomerInvocable.InvocableInput();
        input.requestXml = '<SomeRequest>Example</SomeRequest>';
        
        List<ProntoAddCustomerInvocable.InvocableOutput> outputs =
            ProntoAddCustomerInvocable.postNewCustomer(
                new List<ProntoAddCustomerInvocable.InvocableInput> { input }
            );
        
        // Assertions
        System.assertEquals(1, outputs.size(), 'One record');
        ProntoAddCustomerInvocable.InvocableOutput out = outputs[0];
        
        System.assertEquals(false, out.isSuccessful, 'Should not be successful');
        System.assertEquals('SF500', out.errorCode, 'Set by the catch block');
        System.assertNotEquals(null, out.errorDesc, 'Should contain some parse error message');
    }
}