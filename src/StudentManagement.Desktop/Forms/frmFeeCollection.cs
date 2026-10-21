using StudentManagement.UserObjects.Objects;
using StudentManagement.BusinessLayer;
using StudentManagement.Desktop.Helpers;
using StudentManagement.Desktop.Theme;
using StudentManagement.UserObjects.Enums;

using System;
using System.ComponentModel;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace StudentManagement.Desktop.Forms
{
    [DesignerCategory("Form")]
    public partial class frmFeeCollection : Form
    {
        private StudentManager? _students;
        private StudentManager Students => _students ??= new StudentManager();
        private FeeManager? _fees;
        private FeeManager Fees => _fees ??= new FeeManager();
        private StudentDto? _student;
        private List<CheckBox> _monthChecks = new();
        private List<StudentDto> _lookup = new();
        private List<ClassDto> _classes = new();
        private bool _suppressStudentFilter;

        /// <summary>Parameterless constructor required by the WinForms designer.</summary>
        public frmFeeCollection()
        {
            InitializeComponent();
            if (DesignTime.IsActive)
                return;
            UITheme.ApplyForm(this);
            BindPaymentMethods();
            BuildMonthMatrix();
            WireOptionalFeeEvents();
            Load += async (_, _) => await LoadStudentLookupAsync();
        }

        private async Task LoadStudentLookupAsync()
        {
            if (DesignTime.IsActive)
                return;

            _suppressStudentFilter = true;
            try
            {
                _lookup = (await Students.GetLookupAsync()).ToList();
                _classes = (await Students.GetClassesAsync()).ToList();
                _classes.Insert(0, new ClassDto { ClassId = 0, ClassName = "All Classes" });
                cboClass.DisplayMember = nameof(ClassDto.ClassName);
                cboClass.ValueMember = nameof(ClassDto.ClassId);
                cboClass.DataSource = _classes;
                RefreshStudentList();
                cboStudent.SelectedIndex = -1;
                ClearBio();
            }
            finally
            {
                _suppressStudentFilter = false;
            }
        }

        private void RefreshStudentList()
        {
            var classId = StudentComboBinder.TryGetSelectedInt(cboClass);
            StudentComboBinder.Bind(cboStudent, _lookup, txtStudentSearch.Text, classId);

            var count = cboStudent.Items.Count;
            var classLabel = classId is int id
                ? (_classes.FirstOrDefault(c => c.ClassId == id)?.ClassName ?? $"Class {id}")
                : "All Classes";
            lblSearchHint.Text = count == 0
                ? $"No students in {classLabel} match this search."
                : $"Showing {count} student(s) · {classLabel}. Format: REG — Name (Class · Roll).";
        }

        private void txtStudentSearch_TextChanged(object? sender, EventArgs e)
        {
            if (_suppressStudentFilter) return;
            RefreshStudentList();
        }

        private void cboClass_SelectedIndexChanged(object? sender, EventArgs e)
        {
            if (_suppressStudentFilter) return;
            RefreshStudentList();
        }

        private async void cboStudent_SelectedIndexChanged(object? sender, EventArgs e)
        {
            if (_suppressStudentFilter || DesignTime.IsActive)
                return;

            var studentId = StudentComboBinder.TryGetSelectedInt(cboStudent);
            if (studentId is null)
            {
                ClearBio();
                Recalc();
                return;
            }

            await SelectStudentAsync(studentId.Value);
        }

        private async Task SelectStudentAsync(int studentId)
        {
            try
            {
                _student = await Students.GetByIdAsync(studentId);
                if (_student is null)
                {
                    ClearBio();
                    Recalc();
                    return;
                }

                lblBioName.Text = _student.FullName;
                lblBioReg.Text = _student.RegistrationNo;
                lblBioClass.Text = $"{_student.ClassName} / {_student.SectionName}  ·  Roll {_student.RollNumber}";
                lblBioDue.Text = $"Net Due: ৳ {_student.NetDue:N2}";
                lblBioDue.ForeColor = _student.NetDue > 0 ? UITheme.Danger : UITheme.Success;
                lblBioPhone.Text = _student.GuardianPhone;
                txtTuitionUnit.Text = _student.MonthlyTuitionFee.ToString("0.##");
                ApplyAutoTransportFee();
                Recalc();
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, "Student Load Failed", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
        }

        private void BindPaymentMethods()
        {
            var methods = new AcademicManager().GetPaymentMethods();
            cboPaymentMethod.DisplayMember = nameof(PaymentMethodDto.Name);
            cboPaymentMethod.ValueMember = nameof(PaymentMethodDto.PaymentMethodId);
            cboPaymentMethod.DataSource = methods;
            if (cboPaymentMethod.Items.Count > 0)
                cboPaymentMethod.SelectedIndex = 0;
        }

        private PaymentMethod ReadSelectedPaymentMethod()
        {
            if (cboPaymentMethod.SelectedValue != null)
                return (PaymentMethod)Convert.ToInt32(cboPaymentMethod.SelectedValue);
            return PaymentMethod.Cash;
        }

        private void WireOptionalFeeEvents()
        {
            foreach (TextBox box in GetOptionalFeeBoxes())
                WireAmountBox(box);

            WireAmountBox(txtFine);
            WireAmountBox(txtWaiver);
            WireAmountBox(txtTuitionUnit);
        }

        private void WireAmountBox(TextBox box)
        {
            box.TextChanged += (_, _) => Recalc();
            box.Leave += (_, _) =>
            {
                if (string.IsNullOrWhiteSpace(box.Text))
                    box.Text = "0";
            };
        }

        private static decimal ParseAmount(string? text)
        {
            if (string.IsNullOrWhiteSpace(text))
                return 0;
            if (decimal.TryParse(text.Trim(), NumberStyles.Number, CultureInfo.CurrentCulture, out var v))
                return v;
            if (decimal.TryParse(text.Trim(), NumberStyles.Number, CultureInfo.InvariantCulture, out v))
                return v;
            return 0;
        }

        private IEnumerable<TextBox> GetOptionalFeeBoxes()
        {
            yield return txtRegistrationFee;
            yield return txtAdmissionFee;
            yield return txtTransportFee;
            yield return txtExaminationFee;
            yield return txtTranscriptFee;
            yield return txtTransferCertificateFee;
            yield return txtHostelFoodCharges;
            yield return txtMiscellaneous;
        }

        private void BuildMonthMatrix()
        {
            flpMonths.Controls.Clear();
            _monthChecks.Clear();
            foreach (var month in FeeManager.BuildMonthMatrix(DateTime.Now.Year))
            {
                var chk = new CheckBox
                {
                    Text = month,
                    AutoSize = true,
                    ForeColor = UITheme.TextPrimary,
                    Margin = new Padding(8, 6, 8, 6)
                };
                chk.CheckedChanged += (_, _) => Recalc();
                _monthChecks.Add(chk);
                flpMonths.Controls.Add(chk);
            }
        }

        private List<NamedFeeAmount> ReadOptionalFees()
        {
            var list = new List<NamedFeeAmount>();
            AddIfPositive(list, "Registration Fee", txtRegistrationFee);
            AddIfPositive(list, "New Admission / Re-admission", txtAdmissionFee);
            AddIfPositive(list, "Monthly Transport Fee", txtTransportFee);
            AddIfPositive(list, "Examination Fee (Term / Annual)", txtExaminationFee);
            AddIfPositive(list, "Transcript / Testimonial / Certificate", txtTranscriptFee);
            AddIfPositive(list, "Transfer Certificate / Letter", txtTransferCertificateFee);
            AddIfPositive(list, "Hostel Food Charges", txtHostelFoodCharges);
            AddIfPositive(list, "Miscellaneous", txtMiscellaneous);
            return list;
        }

        private static void AddIfPositive(List<NamedFeeAmount> list, string name, TextBox box)
        {
            var amount = ParseAmount(box.Text);
            if (amount > 0)
                list.Add(new NamedFeeAmount { Name = name, Amount = amount });
        }

        private void ClearBio()
        {
            _student = null;
            lblBioName.Text = "—";
            lblBioReg.Text = "—";
            lblBioClass.Text = "—";
            lblBioDue.Text = "—";
            lblBioPhone.Text = "—";
            txtTransportFee.ReadOnly = false;
            txtTransportFee.Text = string.Empty;
        }

        /// <summary>
        /// When transport is Active, auto-fill Monthly Transport Fee box from selected months
        /// (only months after the activation month count).
        /// </summary>
        private void ApplyAutoTransportFee()
        {
            if (_student is null || !_student.TransportActive || _student.MonthlyTransportFee <= 0)
            {
                txtTransportFee.ReadOnly = false;
                return;
            }

            var periods = _monthChecks.Where(c => c.Checked).Select(c => c.Text).ToList();
            var auto = FeeManager.CalculateAutoTransportFee(_student, periods);
            var text = auto.ToString("0.##");
            if (!string.Equals(txtTransportFee.Text, text, StringComparison.Ordinal))
                txtTransportFee.Text = text;
            txtTransportFee.ReadOnly = true;

            var billable = FeeManager.CountBillableTransportMonths(
                periods, _student.TransportActive, _student.TransportActivatedOn);
            txtTransportFee.Tag = billable > 0
                ? $"Auto: {_student.MonthlyTransportFee:0.##} × {billable} month(s)"
                : "Transport bills from the month after activation — select later months.";
        }

        private void Recalc()
        {
            if (_student is null)
            {
                lblNetPayable.Text = "৳ 0.00";
                lblNetPayable.ForeColor = UITheme.Success;
                lblTuitionTotal.Text = "Tuition: ৳ 0.00";
                return;
            }

            ApplyAutoTransportFee();

            var months = _monthChecks.Count(c => c.Checked);
            var unit = ParseAmount(txtTuitionUnit.Text);
            var fine = ParseAmount(txtFine.Text);
            var waiver = ParseAmount(txtWaiver.Text);
            var otherFees = ReadOptionalFees();
            var otherTotal = otherFees.Sum(f => f.Amount);
            var tuition = unit * months;
            var net = FeeManager.CalculateNetPayable(tuition, fine, waiver, otherTotal);

            var parts = new List<string> { $"Tuition: ৳ {tuition:N2}" };
            if (otherTotal > 0) parts.Add($"Other: ৳ {otherTotal:N2}");
            if (fine > 0) parts.Add($"Fine: ৳ {fine:N2}");
            if (waiver > 0) parts.Add($"Waiver: −৳ {waiver:N2}");
            lblTuitionTotal.Text = string.Join("  ·  ", parts);
            lblNetPayable.Text = $"৳ {net:N2}";
            lblNetPayable.ForeColor = UITheme.Success;
        }

        private async void btnCollect_Click(object? sender, EventArgs e)
        {
            if (_student is null)
            {
                MessageBox.Show("Select a student first.", "Fee Collection", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }

            if (DesignTime.IsActive)
                return;

            try
            {
                btnCollect.Enabled = false;
                var periods = _monthChecks.Where(c => c.Checked).Select(c => c.Text).ToList();
                var unit = ParseAmount(txtTuitionUnit.Text);
                var fine = ParseAmount(txtFine.Text);
                var waiver = ParseAmount(txtWaiver.Text);
                var otherFees = ReadOptionalFees();

                var result = await Fees.CollectAsync(new FeeCollectionRequest
                {
                    StudentId = _student.StudentId,
                    FeePeriods = periods,
                    TuitionAmount = unit * periods.Count,
                    FineAmount = fine,
                    WaiverAmount = waiver,
                    OtherFees = otherFees,
                    PaymentMethod = ReadSelectedPaymentMethod(),
                    TransactionRef = txtTxnRef.Text.Trim(),
                    Remarks = txtRemarks.Text.Trim(),
                    CollectedByUserId = AppSession.Current?.UserId ?? 0
                });

                using (var preview = new frmReceiptPreview(
                    result,
                    AppSession.InstitutionName,
                    AppSession.InstitutionCampus))
                {
                    preview.ShowDialog(FindForm());
                }

                ClearFormAfterCollect();
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, "Collection Failed", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
            finally
            {
                btnCollect.Enabled = true;
            }
        }

        private void ClearFormAfterCollect()
        {
            _suppressStudentFilter = true;
            try
            {
                txtStudentSearch.Clear();
                if (cboClass.Items.Count > 0)
                    cboClass.SelectedIndex = 0;
                RefreshStudentList();
                cboStudent.SelectedIndex = -1;
                ClearBio();
            }
            finally
            {
                _suppressStudentFilter = false;
            }

            foreach (var chk in _monthChecks)
                chk.Checked = false;

            foreach (var box in GetOptionalFeeBoxes())
            {
                box.ReadOnly = false;
                box.Text = "0";
            }

            txtTuitionUnit.Clear();
            txtFine.Text = "0";
            txtWaiver.Text = "0";
            txtTxnRef.Clear();
            txtRemarks.Clear();

            if (cboPaymentMethod.Items.Count > 0)
                cboPaymentMethod.SelectedIndex = 0;

            lblTuitionTotal.Text = "Tuition: ৳ 0.00";
            lblNetPayable.Text = "৳ 0.00";
            lblNetPayable.ForeColor = UITheme.Success;

            txtStudentSearch.Focus();
        }
    }
}
