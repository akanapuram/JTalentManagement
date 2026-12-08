import { LightningElement, wire, track } from 'lwc';
import getBenefitPlans from '@salesforce/apex/TM_EmployeeHubService.getBenefitPlans';
import getMyElections from '@salesforce/apex/TM_EmployeeHubService.getMyElections';
import submitBenefitElection from '@salesforce/apex/TM_EmployeeHubService.submitBenefitElection';

export default class TmBenefitCenter extends LightningElement {
    @track _plans = [];
    plansLoading = true;
    plansError = false;

    @track _elections = [];
    electionsLoading = true;

    // Map planId -> { coverageLevel, isSubmitting, successMsg, errorMsg }
    @track _planState = {};

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home',       href: '/home',        current: false },
            { label: 'Employment', href: '/employment',  current: false },
            { label: 'Benefits',   href: '/benefits',    current: true  },
            { label: 'Performance',href: '/performance', current: false },
            { label: 'Profile',    href: '/profile',     current: false }
        ]);
    }

    @wire(getBenefitPlans)
    wiredPlans({ data, error }) {
        this.plansLoading = false;
        if (data) {
            this._plans = data;
            const state = {};
            data.forEach(p => {
                state[p.id] = { coverageLevel: '', isSubmitting: false, successMsg: null, errorMsg: null };
            });
            this._planState = state;
        } else if (error) {
            console.error('tmBenefitCenter: getBenefitPlans error', error);
            this.plansError = true;
        }
    }

    @wire(getMyElections)
    wiredElections({ data, error }) {
        this.electionsLoading = false;
        if (data) this._elections = data;
        else if (error) console.error('tmBenefitCenter: getMyElections error', error);
    }

    get benefitPlans() {
        return this._plans.map(p => ({
            ...p,
            selectId: `cov-${p.id}`,
            isSubmitting: this._planState[p.id]?.isSubmitting || false,
            successMsg:   this._planState[p.id]?.successMsg   || null,
            errorMsg:     this._planState[p.id]?.errorMsg     || null
        }));
    }

    get myElections() { return this._elections; }

    get hasPlans()         { return !this.plansLoading && !this.plansError && this._plans.length > 0; }
    get showPlansEmpty()   { return !this.plansLoading && !this.plansError && this._plans.length === 0; }
    get hasElections()     { return !this.electionsLoading && this._elections.length > 0; }
    get showElectionsEmpty(){ return !this.electionsLoading && this._elections.length === 0; }

    handleCoverageChange(event) {
        const planId = event.target.dataset.planId;
        if (this._planState[planId]) {
            this._planState = {
                ...this._planState,
                [planId]: { ...this._planState[planId], coverageLevel: event.target.value }
            };
        }
    }

    async handleElectionSubmit(event) {
        event.preventDefault();
        const planId = event.currentTarget.dataset.planId;
        const state  = this._planState[planId];
        if (!state || !state.coverageLevel) return;

        this._planState = {
            ...this._planState,
            [planId]: { ...state, isSubmitting: true, successMsg: null, errorMsg: null }
        };

        try {
            await submitBenefitElection({ planId, coverageLevel: state.coverageLevel });
            this._planState = {
                ...this._planState,
                [planId]: { ...this._planState[planId], isSubmitting: false, successMsg: 'Election saved!' }
            };
        } catch (err) {
            const msg = err?.body?.message || 'An error occurred.';
            this._planState = {
                ...this._planState,
                [planId]: { ...this._planState[planId], isSubmitting: false, errorMsg: msg }
            };
        }
    }
}
