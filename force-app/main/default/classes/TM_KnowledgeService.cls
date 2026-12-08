/**
 * TM_KnowledgeService — retrieves Lightning Knowledge articles for the
 * Careers and Employee Hub Experience Cloud portals.
 *
 * Knowledge configuration varies by org:
 *  - Standard Lightning Knowledge exposes articles as Knowledge__kav.
 *  - The expected UrlNames are: tm-how-to-apply, tm-interview-process,
 *    tm-review-offer, tm-benefit-elections.
 *
 * All SOQL against Knowledge__kav runs inside a try/catch block so that
 * this class compiles and deploys cleanly even in scratch orgs where
 * Knowledge is not enabled or the object API name differs.  In that case,
 * an empty list is returned rather than surfacing an error to the user.
 */
public with sharing class TM_KnowledgeService {

    // ─── DTO ─────────────────────────────────────────────────────────────────

    public class ArticleResult {
        @AuraEnabled public Id     id      { get; set; }
        @AuraEnabled public String title   { get; set; }
        @AuraEnabled public String urlName { get; set; }
        @AuraEnabled public String summary { get; set; }
    }

    // ─── Well-known article UrlNames for TM portal ───────────────────────────

    private static final List<String> TM_URL_NAMES = new List<String>{
        'tm-how-to-apply',
        'tm-interview-process',
        'tm-review-offer',
        'tm-benefit-elections'
    };

    // ─── Methods ─────────────────────────────────────────────────────────────

    /**
     * Returns published, portal-visible Knowledge articles.
     *
     * @param categoryFilter  Optional text filter applied to Title (case-insensitive
     *                        substring match).  Pass null or blank to return all TM
     *                        articles.
     *
     * If Knowledge is not enabled or the query fails for any reason, an empty
     * list is returned so dependent LWC components degrade gracefully.
     */
    @AuraEnabled(cacheable=true)
    public static List<ArticleResult> getArticles(String categoryFilter) {
        List<ArticleResult> results = new List<ArticleResult>();

        try {
            // Build dynamic SOQL so this method compiles in any org.
            // The WHERE clause targets both the well-known TM UrlNames
            // AND the standard visibility flags.
            String urlNameList = '(\'' + String.join(TM_URL_NAMES, '\',\'') + '\')';

            String query =
                'SELECT Id, Title, UrlName, Summary '
              + 'FROM Knowledge__kav '
              + 'WHERE PublishStatus = \'Online\' '
              +   'AND IsVisibleInPkb = true '
              +   'AND UrlName IN ' + urlNameList
              + ' ORDER BY Title ASC '
              + 'LIMIT 50';

            List<SObject> articles = Database.query(query);

            String lowerFilter = String.isNotBlank(categoryFilter)
                ? categoryFilter.toLowerCase()
                : null;

            for (SObject art : articles) {
                String title = (String) art.get('Title');
                if (lowerFilter != null
                    && (title == null || !title.toLowerCase().contains(lowerFilter))) {
                    continue;
                }
                ArticleResult r = new ArticleResult();
                r.id      = (Id)     art.get('Id');
                r.title   = title;
                r.urlName = (String) art.get('UrlName');
                r.summary = (String) art.get('Summary');
                results.add(r);
            }
        } catch (Exception ex) {
            // Knowledge not configured or object API differs — return empty
            // list rather than surface a deploy-breaking compile error.
            System.debug(LoggingLevel.WARN,
                'TM_KnowledgeService.getArticles: Knowledge query failed — '
                + ex.getMessage());
        }

        return results;
    }
}
