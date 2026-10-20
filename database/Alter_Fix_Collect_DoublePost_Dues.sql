/*
================================================================================
 Alter_Fix_Collect_DoublePost_Dues.sql

 Problem: Fee Collection used to post Invoice (debit) + Payment (credit) together.
 That left NetDue unchanged. Today's ৳2500 receipt did not reduce outstanding due.

 Fix (one-time): soft-delete same-day collect invoices whose debit cancelled the
 payment, so the payment credit remains and Total Outstanding Due drops.

 Safe for seed data: seed invoices/payments are usually on different dates.

 Run against StudentManagementSDB, then reopen Dashboard.
================================================================================
*/

USE StudentManagementSDB;
GO

SET NOCOUNT ON;

IF OBJECT_ID(N'tempdb..#CollectDoublePost') IS NOT NULL DROP TABLE #CollectDoublePost;

SELECT DISTINCT
    i.InvoiceId,
    i.LedgerId,
    i.StudentId,
    i.InvoiceNo,
    i.Amount,
    p.ReceiptNo,
    p.AmountPaid
INTO #CollectDoublePost
FROM dbo.FeeInvoices i
INNER JOIN dbo.FeePayments p
    ON p.StudentId = i.StudentId
   AND p.IsDeleted = 0
   AND CAST(p.PaymentDate AS DATE) = i.InvoiceDate
   AND p.AmountPaid >= i.Amount
WHERE i.IsDeleted = 0
  AND i.LedgerId IS NOT NULL;

DECLARE @Inv INT = (SELECT COUNT(*) FROM #CollectDoublePost);
PRINT N'Collect double-post invoice pairs found: ' + CAST(@Inv AS NVARCHAR(20));

/* Reverse the invoice DEBIT on the ledger (keep the payment CREDIT). */
UPDATE L
SET IsDeleted = 1,
    UpdatedAt = SYSUTCDATETIME(),
    UpdatedBy = N'fix-collect-double-post'
FROM dbo.StudentLedger L
INNER JOIN #CollectDoublePost X ON X.LedgerId = L.LedgerId
WHERE L.IsDeleted = 0
  AND L.DebitAmount > 0
  AND L.CreditAmount = 0;

PRINT N'Ledger debit rows soft-deleted: ' + CAST(@@ROWCOUNT AS NVARCHAR(20));

UPDATE I
SET IsDeleted = 1,
    UpdatedAt = SYSUTCDATETIME(),
    UpdatedBy = N'fix-collect-double-post'
FROM dbo.FeeInvoices I
INNER JOIN #CollectDoublePost X ON X.InvoiceId = I.InvoiceId
WHERE I.IsDeleted = 0;

PRINT N'FeeInvoices soft-deleted: ' + CAST(@@ROWCOUNT AS NVARCHAR(20));

/* Show new totals so you can verify dashboard */
SELECT
    (SELECT ISNULL(SUM(AmountPaid), 0) FROM dbo.FeePayments
     WHERE IsDeleted = 0 AND CAST(PaymentDate AS DATE) = CAST(GETDATE() AS DATE)) AS CollectionsToday,
    (SELECT ISNULL(SUM(NetDue), 0) FROM dbo.vw_StudentBalanceSummary
     WHERE Status = 1 AND NetDue > 0) AS TotalOutstandingDue;

DROP TABLE #CollectDoublePost;
GO

PRINT N'Done. Reopen Dashboard — Total Outstanding Due should drop by the collect-time invoice amounts.';
GO
