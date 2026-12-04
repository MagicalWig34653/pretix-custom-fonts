from django.db import migrations, models

import pretix_custom_fonts.models


class Migration(migrations.Migration):

    dependencies = [
        ('pretix_custom_fonts', '0003_extend_styles_and_unique_constraint'),
    ]

    operations = [
        migrations.AlterField(
            model_name='customfont',
            name='font_file',
            field=models.FileField(help_text='Only TTF and OTF files are supported.', upload_to=pretix_custom_fonts.models.font_path, verbose_name='Font file'),
        ),
        migrations.AlterField(
            model_name='customfont',
            name='id',
            field=models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID'),
        ),
    ]
