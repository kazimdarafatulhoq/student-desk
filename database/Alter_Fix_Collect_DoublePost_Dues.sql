/*
================================================================================
 Alter_Fix_Collect_DoublePost_Dues.sql

 Problem: Fee Collection used to post Invoice (debit) + Payment (credit) together.
 That left NetDue unchanged.

 Fix (one-time): soft-delete same-day collect invoices whose debit cancelled the
 payment. No temp tables — updates join FeeInvoices + FeePayments directly.

 Run against StudentManagementSDB, then reopen Dashboard.
================================================================================
*/

USE StudentManagementSDB;
GO

SET NOCOUNT ON;

/* Reverse invoice DEBIT rows that were paired with a same-day payment. */
UPDATE L
SET IsDeleted = 1,
    UpdatedAt = SYSUTCDATETIME(),
    UpdatedBy = N'fix-collect-double-post'
FROM dbo.StudentLedger L
INNER JOIN dbo.FeeInvoices i
    ON i.LedgerId = L.LedgerId
   AND i.IsDeleted = 0
INNER JOIN dbo.FeePayments p
    ON p.StudentId = i.StudentId
   AND p.IsDeleted = 0
   AND CAST(p.PaymentDate AS DATE) = i.InvoiceDate
   AND p.AmountPaid >= i.Amount
WHERE L.IsDeleted = 0
  AND L.DebitAmount > 0
  AND L.CreditAmount = 0;

PRINT N'Ledger debit rows soft-deleted: ' + CAST(@@ROWCOUNT AS NVARCHAR(20));

/* Soft-delete those invoices. */
UPDATE i
SET IsDeleted = 1,
    UpdatedAt = SYSUTCDATETIME(),
    UpdatedBy = N'fix-collect-double-post'
FROM dbo.FeeInvoices i
INNER JOIN dbo.FeePayments p
    ON p.StudentId = i.StudentId
   AND p.IsDeleted = 0
   AND CAST(p.PaymentDate AS DATE) = i.InvoiceDate
   AND p.AmountPaid >= i.Amount
WHERE i.IsDeleted = 0
  AND i.LedgerId IS NOT NULL;

PRINT N'FeeInvoices soft-deleted: ' + CAST(@@ROWCOUNT AS NVARCHAR(20));

/* Live totals from views/tables — same sources as Dashboard. */
SELECT
    (SELECT ISNULL(SUM(AmountPaid), 0)
     FROM dbo.FeePayments
     WHERE IsDeleted = 0
       AND CAST(PaymentDate AS DATE) = CAST(GETDATE() AS DATE)) AS CollectionsToday,
    (SELECT ISNULL(SUM(NetDue), 0)
     FROM dbo.vw_StudentBalanceSummary
     WHERE Status = 1 AND NetDue > 0) AS TotalOutstandingDue;
GO

PRINT N'Done. Reopen Dashboard to refresh UI.';
GO
