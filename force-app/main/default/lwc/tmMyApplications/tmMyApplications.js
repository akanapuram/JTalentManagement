import { LightningElement, wire } from 'lwc';
import getMyApplications from '@salesforce/apex/TM_CareersService.getMyApplications';
import getMyExtendedOffers from '@salesforce/apex/TM_OfferPortalService.getMyExtendedOffers';

export default class TmMyApplications extends LightningElement {
    apps = [];
    offers = [];
    isLoading = true;
    errorMessage;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home', href: '/', current: false },
            { label: 'Open Roles', href: '/jobs', current: false },
            { label: 'My Applications', href: '/my-applications', current: true },
            { label: 'Help', href: '/help', current: false }
        ]);
    }

    @wire(getMyApplications)
    wiredApps({ data, error }) {
        if (data) {
            this.apps = data.map((a) => ({
                ...a,
                href: a.jobId ? `/jobs/${a.jobId}` : '/jobs'
            }));
            this.isLoading = false;
        } else if (error) {
            this.errorMessage =
                error.body && error.body.message
                    ? error.body.message
                    : 'Sign in to view applications.';
            this.isLoading = false;
        }
    }

    @wire(getMyExtendedOffers)
    wiredOffers({ data }) {
        if (data) {
            this.offers = data.map((o) => ({
                id: o.Id,
                proposedTitle: o.Proposed_Title__c,
                jobName:
                    o.Job_Application__r &&
                    o.Job_Application__r.Job_Requisition__r &&
                    o.Job_Application__r.Job_Requisition__r.Name,
                href: `/offers/${o.Id}`
            }));
        }
    }

    get hasApps() {
        return !this.isLoading && !this.errorMessage && this.apps.length > 0;
    }
    get showEmpty() {
        return !this.isLoading && !this.errorMessage && this.apps.length === 0;
    }
    get hasOffers() {
        return this.offers && this.offers.length > 0;
    }
}
