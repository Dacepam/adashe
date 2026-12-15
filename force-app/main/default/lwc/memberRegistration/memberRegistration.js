import { LightningElement } from 'lwc';
import registerMember from '@salesforce/apex/AdasheMemberOnboardingController.registerMember';
import validateInvitation from '@salesforce/apex/AdasheMemberOnboardingController.validateInvitation';

export default class MemberRegistration extends LightningElement {
    token = '';
    firstName = '';
    lastName = '';
    email = '';
    password = '';
    confirmPassword = '';
    isLoading = false;
    isComplete = false;
    errorMessage = '';
    successMessage = '';
    validationRequest = 0;

    connectedCallback() {
        const params = new URLSearchParams(window.location.search);
        this.token = params.get('code') || '';
        if (this.token) {
            this.checkInvitation();
        }
    }

    handleTokenChange(event) {
        this.token = event.target.value.trim();
        this.email = '';
        this.errorMessage = '';
        if (this.token) {
            this.checkInvitation();
        }
    }

    async checkInvitation() {
        const requestId = ++this.validationRequest;
        this.isLoading = true;
        this.email = '';
        this.errorMessage = '';
        try {
            const invitedEmail = await validateInvitation({ token: this.token });
            // Ignore an older response if the invitation code changed while it was loading.
            if (requestId === this.validationRequest) {
                this.email = invitedEmail || '';
                if (!this.email) {
                    this.errorMessage = 'The invitation is valid but has no email address. Please ask an administrator to issue a new invitation.';
                }
            }
        } catch (error) {
            if (requestId === this.validationRequest) {
                this.email = '';
                this.errorMessage = error?.body?.message || 'This invitation is invalid or has expired.';
            }
        } finally {
            if (requestId === this.validationRequest) {
                this.isLoading = false;
            }
        }
    }

    handleFirstNameChange(event) { this.firstName = event.target.value; }
    handleLastNameChange(event) { this.lastName = event.target.value; }
    handlePasswordChange(event) { this.password = event.target.value; }
    handleConfirmPasswordChange(event) { this.confirmPassword = event.target.value; }

    async handleRegister() {
        this.errorMessage = '';
        this.successMessage = '';

        // Never submit an empty email. Resolve it from the invitation token first.
        if (!this.email) {
            if (!this.token) {
                this.errorMessage = 'Enter the invitation code from your email.';
                return;
            }
            await this.checkInvitation();
            if (!this.email) {
                return;
            }
        }

        const inputs = [...this.template.querySelectorAll('lightning-input')];
        if (!inputs.every(input => input.reportValidity())) return;

        this.isLoading = true;
        try {
            const result = await registerMember({
                token: this.token,
                firstName: this.firstName,
                lastName: this.lastName,
                email: this.email,
                password: this.password,
                confirmPassword: this.confirmPassword
            });
            this.isComplete = result.success;
            this.successMessage = result.message;
        } catch (error) {
            this.errorMessage = error?.body?.message || 'Registration could not be completed. Please contact Adashe support.';
        } finally {
            this.isLoading = false;
            this.password = '';
            this.confirmPassword = '';
        }
    }
}
