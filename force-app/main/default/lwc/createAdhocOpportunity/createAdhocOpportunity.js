import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import createOpportunity from '@salesforce/apex/FSL_OpportunityCreatorController.createOpportunity';
import getOpportunityStages from '@salesforce/apex/FSL_OpportunityCreatorController.getOpportunityStages';
import searchAccounts from '@salesforce/apex/FSL_OpportunityCreatorController.searchAccounts';

export default class CreateAdhocOpportunity extends NavigationMixin(LightningElement) {
    @track opportunityName = '';
    @track description = '';
    @track amount = '';
    @track selectedAccountId = '';
    @track selectedStage = 'Prospecting';
    @track isLoading = false;
    @track showSuccess = false;
    @track createdOpportunityId = '';

    // Account search
    @track accountSearchTerm = '';
    @track accountOptions = [];
    @track showAccountDropdown = false;
    @track selectedAccountName = '';

    // Stage options
    @track stageOptions = [];

    connectedCallback() {
        console.log('Create Adhoc Opportunity Component Connected');
        this.loadStageOptions();
    }

    // Load available opportunity stages
    loadStageOptions() {
        getOpportunityStages()
            .then(result => {
                this.stageOptions = result.map(stage => ({
                    label: stage.label,
                    value: stage.value
                }));
                
                // Set default stage to first option if available
                if (this.stageOptions.length > 0) {
                    this.selectedStage = this.stageOptions[0].value;
                }
            })
            .catch(error => {
                console.error('Error loading stages:', error);
                this.showErrorToast('Error loading opportunity stages');
            });
    }

    // Handle form field changes
    handleOpportunityNameChange(event) {
        this.opportunityName = event.target.value;
    }

    handleDescriptionChange(event) {
        this.description = event.target.value;
    }

    handleAmountChange(event) {
        this.amount = event.target.value;
    }

    handleStageChange(event) {
        this.selectedStage = event.target.value;
    }

    // Account search functionality
    handleAccountSearch(event) {
        this.accountSearchTerm = event.target.value;
        
        if (this.accountSearchTerm.length >= 2) {
            this.searchAccountsDebounced();
        } else {
            this.accountOptions = [];
            this.showAccountDropdown = false;
        }
    }

    searchAccountsDebounced() {
        // Simple debouncing
        clearTimeout(this.searchTimeout);
        this.searchTimeout = setTimeout(() => {
            this.performAccountSearch();
        }, 300);
    }

    performAccountSearch() {
        searchAccounts({ searchTerm: this.accountSearchTerm })
            .then(result => {
                this.accountOptions = result.map(account => ({
                    id: account.Id,
                    name: account.Name,
                    details: account.BillingCity ? `${account.BillingCity}, ${account.BillingState}` : ''
                }));
                this.showAccountDropdown = this.accountOptions.length > 0;
            })
            .catch(error => {
                console.error('Error searching accounts:', error);
                this.accountOptions = [];
                this.showAccountDropdown = false;
            });
    }

    handleAccountSelect(event) {
        const selectedId = event.currentTarget.dataset.accountId;
        const selectedAccount = this.accountOptions.find(acc => acc.id === selectedId);
        
        if (selectedAccount) {
            this.selectedAccountId = selectedAccount.id;
            this.selectedAccountName = selectedAccount.name;
            this.accountSearchTerm = selectedAccount.name;
            this.showAccountDropdown = false;
        }
    }

    clearAccountSelection() {
        this.selectedAccountId = '';
        this.selectedAccountName = '';
        this.accountSearchTerm = '';
        this.showAccountDropdown = false;
    }

    // Create opportunity
    handleCreateOpportunity() {
        if (!this.validateForm()) {
            return;
        }

        this.isLoading = true;

        const opportunityData = {
            opportunityName: this.opportunityName,
            description: this.description,
            amount: parseFloat(this.amount),
            accountId: this.selectedAccountId || null
        };

        createOpportunity(opportunityData)
            .then(result => {
                if (result.success) {
                    this.createdOpportunityId = result.opportunityId;
                    this.showSuccess = true;
                    this.showSuccessToast(result.message);
                    this.resetForm();
                } else {
                    this.showErrorToast(result.errorMessage);
                }
            })
            .catch(error => {
                console.error('Error creating opportunity:', error);
                this.showErrorToast('Failed to create opportunity: ' + error.body?.message || error.message);
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    // Form validation
    validateForm() {
        const inputs = this.template.querySelectorAll('lightning-input, lightning-textarea, lightning-combobox');
        let isValid = true;

        inputs.forEach(input => {
            if (!input.checkValidity()) {
                input.reportValidity();
                isValid = false;
            }
        });

        // Additional validation for amount
        if (this.amount && parseFloat(this.amount) <= 0) {
            this.showErrorToast('Amount must be greater than 0');
            isValid = false;
        }

        return isValid;
    }

    // Reset form after successful creation
    resetForm() {
        this.opportunityName = '';
        this.description = '';
        this.amount = '';
        this.clearAccountSelection();
        this.selectedStage = this.stageOptions.length > 0 ? this.stageOptions[0].value : 'Prospecting';
    }

    // Navigate to created opportunity
    viewOpportunity() {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: this.createdOpportunityId,
                objectApiName: 'Opportunity',
                actionName: 'view'
            }
        });
    }

    // Create another opportunity
    createAnother() {
        this.showSuccess = false;
        this.createdOpportunityId = '';
    }

    // Utility methods for toast notifications
    showSuccessToast(message) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: message,
                variant: 'success'
            })
        );
    }

    showErrorToast(message) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: message,
                variant: 'error'
            })
        );
    }

    // Getters for conditional rendering
    get isFormDisabled() {
        return this.isLoading || this.showSuccess;
    }

    get hasAccountSelected() {
        return this.selectedAccountId && this.selectedAccountName;
    }

    get isOffline() {
        return !navigator.onLine;
    }
}
