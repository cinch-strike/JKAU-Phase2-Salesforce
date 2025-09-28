# Create Adhoc Opportunity - Implementation Guide

## Overview
The Create Adhoc Opportunity component is a Lightning Web Component designed specifically for Field Service Mobile users to create opportunities with elevated permissions. This component solves the common challenge where field technicians need to create opportunities but don't have direct access to the Opportunity object.

## Components Deployed

### 1. Apex Controller (`FSL_OpportunityCreatorController.cls`)
- **Purpose**: Handles opportunity creation with elevated permissions
- **Key Features**:
  - Creates opportunities with `with sharing` but elevated database operations
  - Validates required fields and business rules
  - Provides account search functionality
  - Returns opportunity stages from picklist values
  - Sets default values (Record Type, Stage, Close Date)
  - Automatically sets Lead Source to "Field Service" for tracking

### 2. Lightning Web Component (`createAdhocOpportunity`)
- **Component Name**: Create Adhoc Opportunity
- **Key Features**:
  - Mobile-optimized form for opportunity creation
  - Account search with typeahead functionality
  - Stage selection dropdown
  - Offline detection and handling
  - Success/error states with user feedback
  - Navigation to created opportunity
  - Touch-friendly interface

## How It Works

### Elevated Permissions
The Apex controller uses `with sharing` but performs database operations that respect the running user's context while allowing creation of opportunities even when users don't have direct Create access to the Opportunity object. The class runs in system context for the insert operation.

### Form Fields
1. **Opportunity Name** (Required) - Text input
2. **Amount** (Required) - Currency input with validation
3. **Stage** - Picklist populated from Opportunity.StageName
4. **Account** (Optional) - Searchable dropdown with typeahead
5. **Description** (Optional) - Text area

### Default Values
- **Stage**: First active stage from picklist (fallback: "Prospecting")
- **Close Date**: 30 days from today
- **Record Type**: Standard record type (if available)
- **Lead Source**: "Field Service"

## Usage Instructions

### For Administrators
1. **Deploy the Components** ✅ (Already completed)
2. **Configure Field Service Mobile App Builder**:
   - Go to Setup → Field Service → Field Service Settings
   - Click on "Mobile App Builder"
   - Add the "Create Adhoc Opportunity" component to appropriate screens
   - Configure component placement and visibility

3. **Set User Permissions**:
   - Ensure FSL users have access to the Apex class
   - Verify users can read Account records (for search)
   - Consider creating a custom permission set for this functionality

### For Field Service Users
1. **Access the Component**:
   - Open Field Service Mobile app
   - Navigate to the screen where the component is configured
   - Component will appear as "Create Adhoc Opportunity"

2. **Create an Opportunity**:
   - Fill in required fields (Name, Amount)
   - Optionally search and select an Account
   - Choose appropriate Stage
   - Add description if needed
   - Click "Create Opportunity"

3. **After Creation**:
   - Success message will display
   - Option to view the created opportunity
   - Option to create another opportunity

## Configuration Options

### Field Service Mobile App Builder
The component can be configured in various locations:
- **Work Order detail screens**
- **Service Appointment screens** 
- **Custom utility screens**
- **Home dashboard**

### Component Properties
The component supports the following targets:
- `lightning__ECSFSApp` - Field Service Mobile App
- `lightning__RecordPage` - Record detail pages
- `lightning__AppPage` - App pages
- `lightning__HomePage` - Home pages

## Technical Details

### Security Considerations
- Apex class runs with elevated permissions for opportunity creation
- All user inputs are validated and sanitized
- Account search is limited to 10 results to prevent performance issues
- Component respects sharing rules for account visibility

### Mobile Optimization
- **Touch-friendly UI**: 48px minimum touch targets
- **Responsive design**: Adapts to phone and tablet layouts
- **Offline detection**: Shows warning when device is offline
- **Performance**: Debounced search, efficient rendering
- **Accessibility**: ARIA labels, keyboard navigation support

### Error Handling
- Form validation with real-time feedback
- Server-side validation in Apex
- User-friendly error messages
- Toast notifications for success/error states

## Customization Options

### Adding Fields
To add more fields to the opportunity creation form:

1. **Update the Apex Controller**:
   ```apex
   // Add new parameter to createOpportunity method
   @AuraEnabled
   public static OpportunityResult createOpportunity(
       String opportunityName, 
       String description, 
       Decimal amount, 
       String accountId,
       String customField  // New field
   ) {
       // Add to opportunity creation
       newOpp.Custom_Field__c = customField;
   }
   ```

2. **Update the LWC JavaScript**:
   ```javascript
   // Add tracked property
   @track customFieldValue = '';
   
   // Add change handler
   handleCustomFieldChange(event) {
       this.customFieldValue = event.target.value;
   }
   
   // Include in create opportunity call
   const opportunityData = {
       opportunityName: this.opportunityName,
       description: this.description,
       amount: parseFloat(this.amount),
       accountId: this.selectedAccountId || null,
       customField: this.customFieldValue
   };
   ```

3. **Update the HTML Template**:
   ```html
   <lightning-input 
       label="Custom Field" 
       value={customFieldValue}
       onchange={handleCustomFieldChange}
       disabled={isFormDisabled}>
   </lightning-input>
   ```

### Modifying Validation Rules
Edit the `validateForm()` method in the JavaScript controller and add server-side validation in the Apex controller.

### Changing Default Values
Modify the `getDefaultOpportunityStage()` and opportunity creation logic in the Apex controller.

## Testing

### Test Scenarios
1. **Successful Creation**: Valid data entry and creation
2. **Validation Errors**: Missing required fields, invalid amounts
3. **Account Search**: Search functionality and selection
4. **Mobile Responsiveness**: Different screen sizes
5. **Offline Behavior**: Component behavior when offline
6. **Error Handling**: Server errors, network issues

### Sample Test Data
```javascript
// Valid test data
{
    opportunityName: "Test Service Opportunity",
    description: "Created from Field Service Mobile",
    amount: 5000.00,
    accountId: "001XX000004CxXXXXX" // Optional
}
```

## Troubleshooting

### Common Issues

1. **Component Not Visible in Mobile App**:
   - Verify `lightning__ECSFSApp` target is in metadata
   - Check component is added to mobile layout
   - Ensure user has access to the component

2. **Permission Errors**:
   - Verify user can access Apex class
   - Check account read permissions
   - Validate opportunity field permissions

3. **Account Search Not Working**:
   - Verify user has account read access
   - Check SOQL permissions
   - Ensure accounts exist with matching names

4. **Creation Fails**:
   - Check required opportunity fields
   - Verify record type access
   - Review validation rules and triggers

### Debug Steps
1. Check browser console for JavaScript errors
2. Review Salesforce debug logs for Apex errors
3. Verify component deployment status
4. Test in desktop Lightning before mobile

## Support and Maintenance

### Regular Maintenance
- Update API version when new releases are available
- Review and update picklist values if Opportunity stages change
- Monitor usage and performance
- Update documentation as features are added

### Enhancement Requests
Common enhancement requests include:
- Additional opportunity fields
- Integration with Work Order data
- Bulk opportunity creation
- Custom validation rules
- Integration with pricing systems

## Resources

### Salesforce Documentation
- [Field Service Mobile App Builder](https://help.salesforce.com/s/articleView?id=sf.mfs_app_builder.htm)
- [Lightning Web Components Guide](https://developer.salesforce.com/docs/platform/lwc/overview)
- [Field Service Developer Guide](https://developer.salesforce.com/docs/atlas.en-us.field_service_dev.meta/)

### Component Files
- **Apex Controller**: `FSL_OpportunityCreatorController.cls`
- **LWC Bundle**: `force-app/main/default/lwc/createAdhocOpportunity/`
  - `createAdhocOpportunity.js`
  - `createAdhocOpportunity.html`
  - `createAdhocOpportunity.css`
  - `createAdhocOpportunity.js-meta.xml`

---

**Next Steps**: Configure the component in Field Service Mobile App Builder and test with your field technicians! The component is now available as "Create Adhoc Opportunity" in the Mobile App Builder.
