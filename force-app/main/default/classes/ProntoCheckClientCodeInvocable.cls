public with sharing class ProntoCheckClientCodeInvocable {

    // Input wrapper from Flow
    public class InvocableInput {
        @InvocableVariable(required=true label='Client Code')
        public String clientCodeToCheck;
    }
    
    // Output wrapper to Flow
    public class InvocableOutput {
        @InvocableVariable(label='Already Exists?')
        public Boolean alreadyExists;

        @InvocableVariable(label='Returned Client Code')
        public String clientCode;

        @InvocableVariable(label='Successful')
        public Boolean isSuccessful;

        @InvocableVariable(label='Error Code')
        public String errorCode;

        @InvocableVariable(label='Error Description')
        public String errorDesc;
    }

    @InvocableMethod(label='Check Client Code if Existing in Pronto'
                     description='Calls login, checks customer client code.')
    public static List<InvocableOutput> checkClientCode(List<InvocableInput> requests) {
        
        List<InvocableOutput> results = new List<InvocableOutput>();
        
        for (InvocableInput req : requests) {
            
            InvocableOutput output = new InvocableOutput();
            output.isSuccessful = false; // default to false until proven successful

            try {
                // ---- 1) Login call ----
                HttpRequest loginRequest = new HttpRequest();
                // Named Credential + path to login endpoint
                Boolean isSandbox = [SELECT Id, isSandbox FROM Organization LIMIT 1].isSandbox;
                String baseEndpoint = (isSandbox) ? 'callout:ProntoXiDevNamedCredentials' : 'callout:ProntoXiProdNamedCredentials';
                loginRequest.setEndpoint(baseEndpoint + '/login');
                loginRequest.setMethod('POST');

                // Named Credential handles Username/Password

                Http http = new Http();
                HTTPResponse loginResponse = http.send(loginRequest);

                // Parse token from login response
                Dom.Document loginDoc = new Dom.Document();
                loginDoc.load(loginResponse.getBody());

                Dom.XmlNode root = loginDoc.getRootElement(); // <AuthInfo>
                Dom.XmlNode tokenNode = root.getChildElement('token', null);
                String token = (tokenNode != null) ? tokenNode.getText() : null;

                // Check <AuthStatus>
                Dom.XmlNode authStatusNode = root.getChildElement('AuthStatus', null);
                Dom.XmlNode idNode = authStatusNode.getChildElement('Id', null);
                Dom.XmlNode descNode = authStatusNode.getChildElement('Description', null);

                String statusId = (idNode != null) ? idNode.getText() : null;
                String statusDesc = (descNode != null) ? descNode.getText() : null;

                // ---- Check if login was successful ----
                if (statusId == '200') {
                    
                    // ---- 2) Post new customer using the token ----
                    HttpRequest custRequest = new HttpRequest();
                    custRequest.setEndpoint(baseEndpoint + '/api/cusgetcustomers');
                    custRequest.setMethod('POST');
                    custRequest.setHeader('X-pronto-token', token);
                    
                    // Body is the XML from Flow 
                    // Since input is just client Code, we will build the xml to just add client code; we just need to check if it exists
                    String requestXml = '<CusGetCustomersRequest><Parameters><CustomerCode>' + req.clientCodeToCheck + '</CustomerCode>';
                    requestXML += '</Parameters><RequestFields><Customers><Customer><CustomerCode/></Customer></Customers></RequestFields></CusGetCustomersRequest>';

                    custRequest.setBody(requestXml);

                    HTTPResponse custResponse = http.send(custRequest);
                    String responseBody = custResponse.getBody();

                    // Parse the response
                    Dom.Document responseDoc = new Dom.Document();
                    responseDoc.load(responseBody);
                    Dom.XmlNode rootNode = responseDoc.getRootElement();

                    // Because the error sample has a default namespace, let’s get the namespace from root:
                    String rootNs = rootNode.getNamespace();

                    // 2a) Check overall <APIResponseStatus>/<Code>
                    Dom.XmlNode apiRespStatusNode = rootNode.getChildElement('APIResponseStatus', rootNs);
                    Dom.XmlNode codeNode = (apiRespStatusNode != null) 
                        ? apiRespStatusNode.getChildElement('Code', rootNs) 
                        : null;
                    
                    String statusCode = (codeNode != null) ? codeNode.getText() : null;

                    // 2b) If <Code> != 'OK', treat as error
                    if (statusCode != 'OK') {
                        output.errorCode = 'APIResponseStatus.Code';
                        output.errorDesc = 'Response code was: ' + statusCode;
                        // no customerCode
                        results.add(output);
                        return results;
                    }

                    // 2c) Check if there are <APIErrors>
                    Dom.XmlNode apiErrorsNode = (apiRespStatusNode != null) 
                        ? apiRespStatusNode.getChildElement('APIErrors', rootNs)
                        : null;

                    if (apiErrorsNode != null) {
                        // There's at least one error
                        Dom.XmlNode apiErrorNode = apiErrorsNode.getChildElement('APIError', rootNs);
                        if (apiErrorNode != null) {
                            // Get the first error's Desc and Code
                            Dom.XmlNode errorDescNode = apiErrorNode.getChildElement('Desc', rootNs);
                            Dom.XmlNode errorCodeNode = apiErrorNode.getChildElement('Code', rootNs);
                            
                            output.errorDesc = (errorDescNode != null) 
                                ? errorDescNode.getText() 
                                : 'Unknown API Error';
                            output.errorCode = (errorCodeNode != null) 
                                ? errorCodeNode.getText() 
                                : 'Unknown API Error Code';

                            // isSuccessful stays false
                            results.add(output);
                            return results;
                        }
                    }

                    // 2d) No errors, so parse <Customers>/<Customer>/<CustomerCode>
                    Dom.XmlNode customersNode = rootNode.getChildElement('Customers', rootNs);
                    if (customersNode != null) {
                        Dom.XmlNode customerNode = customersNode.getChildElement('Customer', rootNs);
                        if (customerNode != null) {
                            Dom.XmlNode customerCodeNode = customerNode.getChildElement('CustomerCode', rootNs);
                            if (customerCodeNode != null) {
                                output.clientCode = customerCodeNode.getText();
                                output.alreadyExists = (output.clientCode != null && output.clientCode != '');
                            }
                        }
                    }

                    // Mark success
                    output.isSuccessful = true;
                    // We add this output to the results
                    results.add(output);
                    
                } else {
                    // Login not successful
                    output.errorCode = statusId;
                    output.errorDesc = statusDesc;
                    results.add(output);
                    return results;
                }

            } catch (Exception ex) {
                // Catch-all for unexpected errors
                output.errorCode = 'SF500';
                output.errorDesc = ex.getMessage();
                results.add(output);
                return results;
            }
        }
        
        return results;
    }
}